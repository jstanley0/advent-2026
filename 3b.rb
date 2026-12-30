forest = ARGF.readlines.map(&:strip)
w = forest.map(&:size).max
h = forest.size
t = 0
(1...w).each do |s|
  (0...w-s).each do |x|
    (0...h-s).each do |y|
      (0...s).each do |r|
        t += 1 if forest[y][x + r] == '#' && forest[y + r][x + s] == '#' && forest[y + s - r][x] == '#' && forest[y + s][x + s - r] == '#'
      end
    end
  end
end
puts t
