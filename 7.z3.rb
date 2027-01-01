require 'z3'

solver = Z3::Solver.new
$vars = {}

def var(name, suffix)
  n = "#{name}_#{suffix}"
  $vars[n] ||= Z3.Int(n)
end

ARGF.each_line do |line|
  case line
  when /(\w+) is at (\d+),(\d+)/
    solver.assert(var($1, 'x') == $2.to_i)
    solver.assert(var($1, 'y') == $3.to_i)
  when /(\w+) is ([+-]\d+),([+-]\d+) from (\w+)/
    solver.assert(var($1, 'x') == var($4, 'x') + $2.to_i)
    solver.assert(var($1, 'y') == var($4, 'y') + $3.to_i)
  when /(\w+) is between (\w+) and (\w+)/
    solver.assert(var($1, 'x') == (var($2, 'x') + var($3, 'x')) / 2)
    solver.assert(var($1, 'y') == (var($2, 'y') + var($3, 'y')) / 2)
  else
    raise "unrecognized instruction: #{line}"
  end
end

raise "no solution" unless solver.satisfiable?

model = solver.model
puts model.inspect
puts "#{model[var("SHOVEL", 'x')]},#{model[var("SHOVEL", 'y')]}"
puts "#{model[var("X", 'x')]},#{model[var("X", 'y')]}"
