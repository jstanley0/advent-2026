buttons = ARGF.read.split(/\[|\]/).map(&:strip).reject(&:empty?)

def apply_button(value, button)
  case button
  when /\A(\d)\z/
    value == "0" ? $1 : value + $1
  when /\A\*(\d)\z/
    (value.to_i * $1.to_i).to_s
  when /\A\/(\d)\z/
    (value.to_i / $1.to_i).to_s
  when /\A(\d)->(\d)\z/
    value.gsub($1, $2)
  when "oct"
    value.to_i.to_s(8)
  when "bksp"
    value.size > 1 ? value[0..-2] : "0"
  else
    raise "unrecognized button #{button}"
  end
end

possible_values = Set.new(["0"])
presses = 0

loop do
  last_count = possible_values.size

  possible_values.to_a.each do |value|
    buttons.each do |button|
      new_value = apply_button(value, button)
      possible_values << new_value unless new_value.size > 4
    end
  end
  break if possible_values.size == last_count

  presses += 1
  puts "after #{presses} presses: #{possible_values.size} values summing #{possible_values.sum(&:to_i)}"
end
