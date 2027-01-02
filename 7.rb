require 'byebug'
require 'chunky_png'

class ShovelFinder
  AtInstruction = Struct.new(:x, :y) do
    def ==(rhs); rhs.is_a?(AtInstruction) && x == rhs.x && y == rhs.y; end
  end
  OffsetInstruction = Struct.new(:dx, :dy, :from, :tag) do
    def ==(rhs); rhs.is_a?(OffsetInstruction) && dx == rhs.dx && dy == rhs.dy && from == rhs.from; end
  end
  BetweenInstruction = Struct.new(:a, :b, :tag) do
    def ==(rhs); rhs.is_a?(BetweenInstruction) && [a, b].sort == [rhs.a, rhs.b].sort; end
  end
  ExtrapolateInstruction = Struct.new(:a, :b, :tag) do
    def ==(rhs); rhs.is_a?(ExtrapolateInstruction) && a == rhs.a && b == rhs.b; end
  end
  class CycleError < StandardError; end

  def initialize(stream = ARGF)
    @instructions = {}
    @locations = {}

    parse_input(stream)
  end

  def find(thing, history = [])
    sp = " " * history.size
    puts "#{sp}find(#{thing.inspect}, #{history.inspect})"
    location = @locations[thing]
    puts "#{sp}cached => #{location.inspect}" if location
    return location if location

    puts "#{sp}aborting due to cycle" if history.include?(thing)
    raise CycleError if history.include?(thing)

    instructions = @instructions[thing]
    unless instructions
      if (merged_key = @instructions.keys.find { it.split('_').include?(thing) })
        puts "substituting merged key #{merged_key} for #{thing}"
        thing = merged_key
        instructions = @instructions[thing]
      end
    end
    raise "no instructions for #{thing}" unless instructions

    nh = history + [thing]

    instructions.each_with_index do |inst, i|
      puts "#{sp}#{thing}: trying instruction #{i} of #{instructions.size}: #{inst.inspect}"
      begin
        location = case inst
        when AtInstruction
          [inst.x, inst.y]
        when OffsetInstruction
          coord_add(find(inst.from, nh), [inst.dx, inst.dy])
        when BetweenInstruction
          coord_between(find(inst.a, nh), find(inst.b, nh))
        when ExtrapolateInstruction
          coord_extrapolate(find(inst.a, nh), find(inst.b, nh))
        end

        return @locations[thing] = location
      rescue CycleError
        puts "#{sp}rescued, proceeding..."
      end
    end

    raise CycleError, "no non-cyclical instructions for #{thing}"
  end

  def precache
    @instructions.each do |thing, instructions|
      instructions.select { it.is_a?(AtInstruction) }.each do |inst|
        @locations[thing] ||= [inst.x, inst.y]
      end
    end

    loop do
      last_known_count = @locations.size
      puts "known locations: #{last_known_count}"

      @instructions.each do |thing, instructions|
        next if @locations.include?(thing)

        instructions.each do |inst|
          case inst
          when OffsetInstruction
            @locations[thing] = coord_add(@locations[inst.from], [inst.dx, inst.dy]) if @locations.key?(inst.from)
          when BetweenInstruction
            @locations[thing] = coord_between(@locations[inst.a], @locations[inst.b]) if @locations.key?(inst.a) && @locations.key?(inst.b)
          when ExtrapolateInstruction
            @locations[thing] = coord_extrapolate(@locations[inst.a], @locations[inst.b]) if @locations.key?(inst.a) && @locations.key?(inst.b)
          end
        end
      end

      break if @locations.size == last_known_count
    end

    make_graph("after")
    plot_known_locations
  end

  def explore_further
    puts "unique locations: #{@locations.values.uniq.size}"
  end

private

  def add_instruction(thing, instruction)
    @instructions[thing] ||= []
    @instructions[thing] << instruction #unless @instructions[thing].include?(instruction)
  end

  def parse_input(stream)
    stream.each_line do |line|
      instruction = case line
      when /(\w+) is at (\d+),(\d+)/
        AtInstruction.new($2.to_i, $3.to_i)
      when /(\w+) is ([+-]\d+),([+-]\d+) from (\w+)/
        OffsetInstruction.new($2.to_i, $3.to_i, $4)
      when /(\w+) is between (\w+) and (\w+)/
        BetweenInstruction.new($2, $3)
      else
        raise "unrecognized instruction: #{line}"
      end
      add_instruction($1, instruction)
    end
    make_graph("before")
    merge_duplicates
    loop do
      infer_between_instructions
      infer_offset_instructions
      add_reciprocal_instructions
      add_bad_geometry_inferences
      break unless merge_duplicates
    end
  end

  def coord_add(a, b)
    a.zip(b).map(&:sum)
  end

  def coord_between(a, b)
    coord_add(a, b).map { it / 2 }
  end

  def coord_extrapolate(a, b)
    diff = b.zip(a).map { it.inject(:-) }
    coord_add(b, diff)
  end

  def make_graph(tag)
    edge_style = ->(inst) do
      case inst.tag
      when :recip
        "invis" #"dotted"
      when :infer
        "invis" #"dashed"
      else
        "solid"
      end
    end
    edge_color = ->(inst) do
      case inst
      when OffsetInstruction
        "black"
      when BetweenInstruction
        "blue"
      when ExtrapolateInstruction
        "red"
      else
        "green"
      end
    end
    edge_attr = ->(inst) { "[style=#{edge_style[inst]},color=#{edge_color[inst]}]" }
    given = @instructions.select { |_, v| v.any?(AtInstruction) }.map(&:first).to_set
    File.open("7-#{tag}.dot", "w") do |file|
      file << "digraph {\n"
      given.each do |thing|
        file << "#{thing} [color=green]\n"
      end
      @locations.keys.each do |thing|
        file << "#{thing} [color=red]\n" unless given.include?(thing)
      end
      @instructions.each do |thing, instructions|
        instructions.each do |inst|
          case inst
          when OffsetInstruction
            file << "#{thing} -> #{inst.from} #{edge_attr[inst]}\n"
          when BetweenInstruction
            file << "#{thing} -> #{inst.a} #{edge_attr[inst]}\n"
            file << "#{thing} -> #{inst.b} #{edge_attr[inst]}\n"
          when ExtrapolateInstruction
            file << "#{inst.a} -> #{inst.b} #{edge_attr[inst]}\n"
            file << "#{inst.b} -> #{thing} #{edge_attr[inst]}\n"
          end
        end
      end
      file << "}\n"
    end
    `dot -Gsize="100,100" -Tsvg 7-#{tag}.dot > 7-#{tag}.svg`
  end

  def plot_known_locations
    w = @locations.values.map(&:first).max / 10 + 1
    h = @locations.values.map(&:last).max / 10 + 1
    fg = ChunkyPNG::Color.rgb(255, 255, 255)
    bg = ChunkyPNG::Color.rgb(0, 0, 0)
    png = ChunkyPNG::Image.new(w, h, bg)
    @locations.values.each do |x, y|
      png[x / 10, y / 10] = fg
    end
    png.save("7.known_locations.png")
  end

  def infer_between_instructions
    inst_dup = @instructions.dup
    inst_dup.each do |target1, instructions|
      instructions.each do |hop1|
        if hop1.is_a?(OffsetInstruction)
          from1 = hop1.from

          inst_dup.each do |target2, instructions2|
            instructions2.each do |hop2|
              if hop2.is_a?(OffsetInstruction)
                from2 = hop2.from

                if hop1.dx == hop2.dx && hop1.dy == hop2.dy
                  if target1 == from2
                    add_instruction(target1, BetweenInstruction.new(from1, target2, :infer))
                  elsif target2 == from1
                    add_instruction(target2, BetweenInstruction.new(from2, target1, :infer))
                  end
                elsif hop1.dx == -hop2.dx && hop1.dy == -hop2.dy
                  if target1 == target2
                    add_instruction(target1, BetweenInstruction.new(from1, from2, :infer))
                  elsif from1 == from2
                    add_instruction(from1, BetweenInstruction.new(target1, target2, :infer))
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  def infer_offset_instructions
    inst_dup = @instructions.dup
    inst_dup.each do |target, instructions|
      instructions.each do |offset_inst|
        if offset_inst.is_a?(OffsetInstruction)
          from = offset_inst.from
          # target = from + offset_inst.d
          inst_dup.each do |tween, instructions2|
            instructions2.each do |between_inst|
              if between_inst.is_a?(BetweenInstruction) && between_inst.tag != :infer
                a = between_inst.a
                b = between_inst.b
                # tween = (a + b) / 2
                if target == tween
                  if from == a
                    add_instruction(b, OffsetInstruction.new(offset_inst.dx, offset_inst.dy, tween, :infer))
                  elsif from == b
                    add_instruction(a, OffsetInstruction.new(offset_inst.dx, offset_inst.dy, tween, :infer))
                  end
                elsif target == a
                  if from == tween
                    add_instruction(tween, OffsetInstruction.new(offset_inst.dx, offset_inst.dy, b, :infer))
                  elsif from == b
                    add_instruction(tween, OffsetInstruction.new(offset_inst.dx / 2, offset_inst.dy / 2, b, :infer))
                    add_instruction(a, OffsetInstruction.new(offset_inst.dx / 2, offset_inst.dy / 2, tween, :infer))
                  end
                elsif target == b
                  if from == tween
                    add_instruction(tween, OffsetInstruction.new(offset_inst.dx, offset_inst.dy, a, :infer))
                  elsif from == a
                    add_instruction(tween, OffsetInstruction.new(offset_inst.dx / 2, offset_inst.dy / 2, a, :infer))
                    add_instruction(b, OffsetInstruction.new(offset_inst.dx / 2, offset_inst.dy / 2, tween, :infer))
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  def add_reciprocal_instructions
    @instructions.dup.each do |thing, instructions|
      instructions.each do |inst|
        case inst
        when OffsetInstruction
          add_instruction(inst.from, OffsetInstruction.new(-inst.dx, -inst.dy, thing, :recip))
        when BetweenInstruction
          add_instruction(inst.a, ExtrapolateInstruction.new(inst.b, thing, :recip))
          add_instruction(inst.b, ExtrapolateInstruction.new(inst.a, thing, :recip))
        end
      end
    end
  end

  def add_bad_geometry_inferences
    @instructions.each do |thing, instructions|
      instructions.each do |inst|
        if inst.is_a?(BetweenInstruction)
          a_offsets = @instructions[inst.a].select { it.is_a?(OffsetInstruction) }
          b_offsets = @instructions[inst.b].select { it.is_a?(OffsetInstruction) }
          if a_offsets.size == 1 && b_offsets.size == 1 &&
             a_offsets[0].dx == b_offsets[0].dx &&
             a_offsets[0].dy == b_offsets[0].dy
            a_from = a_offsets[0].from
            b_from = b_offsets[0].from
            a_from_extraps = @instructions[a_from].select { it.is_a?(ExtrapolateInstruction) }
            b_from_extraps = @instructions[b_from].select { it.is_a?(ExtrapolateInstruction) }
            if a_from_extraps.size == 1 && b_from_extraps.size == 1 &&
               a_from_extraps[0].a == b_from && b_from_extraps[0].a == a_from &&
               a_from_extraps[0].b == b_from_extraps[0].b
              add_instruction(thing,
                OffsetInstruction.new(a_offsets[0].dx, a_offsets[0].dy, a_from_extraps[0].b, :infer))
              add_instruction(a_from_extraps[0].b,
                OffsetInstruction.new(-a_offsets[0].dx, -a_offsets[0].dy, thing, :recip))
            end
          end
        end
      end
    end
  end

  def find_duplicates
    dupes = {}
    add_dup = ->(thing1, thing2) do
      dupes[thing1] = ((dupes[thing1] || [thing1]) + (dupes[thing2] || [thing2])).uniq
      dupes[thing2] = ((dupes[thing2] || [thing2]) + (dupes[thing1] || [thing1])).uniq
    end
    @instructions.each do |thing1, instructions|
      instructions.each do |inst1|
        @instructions.each do |thing2, instructions2|
          instructions2.each do |inst2|
            if inst1 == inst2 && thing1 != thing2
              add_dup[thing1, thing2]
            elsif inst1.is_a?(BetweenInstruction) && inst2.is_a?(BetweenInstruction) && thing1 == thing2
              if inst1.a == inst2.a && inst1.b != inst2.b
                add_dup[inst1.b, inst2.b]
              elsif inst1.a != inst2.a && inst1.b == inst2.b
                add_dup[inst1.a, inst2.a]
              end
            end
          end
        end
      end
    end
    dupes
  end

  def merge_duplicates
    merged = false
    loop do
      dupes = find_duplicates
      return merged if dupes.empty?

      puts "merging #{dupes.size} duplicates..."

      replacements = {}
      dupes.each do |thing, dupes|
        # because dupes may be further merged on later passes
        replacements[thing] = dupes.join('_').split('_').uniq.sort.join('_')
      end

      new_instructions = {}
      @instructions.each do |thing, instructions|
        key = replacements[thing] || thing
        new_instructions[key] = merge_instructions(new_instructions[key] || [], instructions, replacements)
      end

      @instructions = new_instructions
      merged = true
    end
  end

  def merge_instructions(prev_list, new_list, replacements)
    new_list = new_list.map { sub_references(it, replacements) }

    ret = prev_list.dup
    new_list.each do |inst|
      ret << inst unless ret.include?(inst) # uniq doesn't work with ==, but this does
    end

    ret
  end

  def sub_references(inst, replacements)
    case inst
    when OffsetInstruction
      OffsetInstruction.new(inst.dx, inst.dy, replacements[inst.from] || inst.from, inst.tag)
    when BetweenInstruction
      BetweenInstruction.new(replacements[inst.a] || inst.a, replacements[inst.b] || inst.b, inst.tag)
    when ExtrapolateInstruction
      ExtrapolateInstruction.new(replacements[inst.a] || inst.a, replacements[inst.b] || inst.b, inst.tag)
    else
      inst
    end
  end

end

finder = ShovelFinder.new
finder.precache
finder.explore_further
puts finder.find('SHOVEL').join(',')
puts finder.find('X').join(',')
