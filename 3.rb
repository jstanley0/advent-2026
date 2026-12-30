forest = ARGF.readlines.map(&:strip)
w = forest.map(&:size).max
h = forest.size
t = 0
(1...w).each do |s|
  (0...w-s).each do |x|
    (0...h-s).each do |y|
      t += 1 if forest[y][x] == '#' && forest[y][x + s] == '#' && forest[y + s][x] == '#' && forest[y + s][x + s] == '#'
    end
  end
end
puts t
