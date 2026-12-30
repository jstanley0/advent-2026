def find_program_segment(length, barcode, prefix = "")
  return prefix if prefix.size == length

  pos = prefix.size
  match_color = nil
  while pos < barcode.size
    unless barcode[pos] == '?'
      if match_color
        return nil unless barcode[pos] == match_color
      else
        match_color = barcode[pos]
      end
    end
    pos += length
  end

  find_program_segment(length, barcode, prefix + (match_color || 'r'))
end

def find_program(barcode)
  (1..barcode.size).each do |length|
    prog = find_program_segment(length, barcode)
    return prog if prog
  end

  nil
end

barcodes = ARGF.readlines.map(&:strip)
puts barcodes.sum { |barcode| find_program(barcode).tap { puts it }.size }

mega_prog = find_program(barcodes.join)
puts mega_prog
puts mega_prog.size
