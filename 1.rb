inv = ARGF.read.split.map(&:to_i).tally.to_a.sort_by(&:last).map(&:first)
puts inv.last(3).inject(:*)
puts inv.first(3).inject(:*)
