ORDER = "roygbv".chars.freeze

def distance(program, sym = 'r')
  program.sum do |c|
    dist = ORDER.index(c) - ORDER.index(sym)
    dist += ORDER.size if dist < 1
    sym = c
    dist
  end
end

prog = ARGF.read.strip.chars
puts distance(prog)

counts = prog.tally
new_prog = []
ORDER.reverse.rotate(-1).each do |sym|
  new_prog.concat(Array.new(counts[sym] || 0, sym))
end
puts distance(new_prog)
