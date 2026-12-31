require_relative "skim"

graph = Hash.new

ARGF.each_line do |line|
  l, r = line.split(?-)
  l = l.to_i
  r = r.split(?,).map(&:to_i)
  graph[l] = (graph[l] || []) | r
  r.each do |node|
    graph[node] = (graph[node] || []) | [l]
  end
end

corners = graph.select { |_, v| v.size == 2 }.map(&:first)
edges = graph.select { |_, v| v.size == 3 }.map(&:first)

raise "did not find four corners" unless corners.size == 4

dim = Math.sqrt(graph.size)
raise "not a square" unless dim - dim.to_i == 0
dim = dim.to_i
raise "too small" if dim < 3
raise "even dimension, no middle" if dim.even?

grid = Skim.new(dim, dim)
used = Set.new
corner = corners.first
used << (grid[0, 0] = corner)
used << (grid[1, 0] = graph[corner][0])
used << (grid[0, 1] = graph[corner][1])
(2...dim - 1).each do |i|
  used << (grid[0, i] = graph[grid[0, i - 1]].reject { used.include?(it) }.find { edges.include?(it) })
  used << (grid[i, 0] = graph[grid[i - 1, 0]].reject { used.include?(it) }.find { edges.include?(it) })
end
used << (grid[0, dim - 1] = graph[grid[0, dim - 2]].reject { used.include?(it) }.find { corners.include?(it) })
used << (grid[dim - 1, 0] = graph[grid[dim - 2, 0]].reject { used.include?(it) }.find { corners.include?(it) })

(1...dim).each do |x|
  (1...dim).each do |y|
    used << (grid[x, y] = (graph[grid[x - 1, y]] & graph[grid[x, y - 1]]).find { !used.include?(it) })
  end
end

puts grid[dim / 2, dim / 2]

def find_diffs(grid, a, b)
  c1 = grid.find_coords(a)
  c2 = grid.find_coords(b)
  dx = c2[0] - c1[0]
  dy = c2[1] - c1[1]
  [dx, dy]
end

gx = -18
gy = 29
dx, dy = find_diffs(grid, 1, 2)
grid = grid.rotate_cw unless dx.abs == gx.abs && dy.abs == gy.abs

dx, dy = find_diffs(grid, 1, 2)
raise "oops" unless dx.abs == gx.abs && dy.abs == gy.abs

grid = grid.flip_h unless dx == gx
grid = grid.flip_v unless dy == gy

x1, y1 = grid.find_coords(1)
ox = 47 - x1
oy = 30 - y1

x2026, y2026 = grid.find_coords(2026)
puts "#{x2026+ox},#{y2026+oy}"
