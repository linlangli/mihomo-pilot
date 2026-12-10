# frozen_string_literal: true
require 'fiddle/import'

module TerminalTable
  extend Fiddle::Importer
  dlload Fiddle.dlopen(nil)
  extern 'int wcwidth(int)'

  def self.width(text)
    text.scan(/\X/).sum do |cluster|
      if cluster.match?(/[\p{Emoji_Presentation}\uFE0F\u20E3]/)
        2
      else
        cluster.codepoints.map { |c| [wcwidth(c), 0].max }.max
      end
    end
  end

  def self.wrap(text, limit)
    lines = [+'']
    used = 0
    text.scan(/\X/).each do |cluster|
      size = width(cluster)
      if used + size > limit
        lines << +''
        used = 0
      end
      lines.last << cluster
      used += size
    end
    lines
  end

  def self.print_rows(title, headers, rows, columns: STDOUT.winsize.last)
    return if rows.empty?
    puts "\n#{title}"
    data = [headers] + rows.map { |row| row.map { |v| v.to_s.gsub(/[[:cntrl:]]/, ' ') } }
    widths = data.transpose.map { |col| col.map { |v| width(v) }.max }
    budget = (columns.positive? ? columns : 80) - 2 * (widths.size - 1)
    if budget < widths.size * 2
      data.drop(1).each { |row| puts headers.zip(row).map { |h, v| "#{h}：#{v}" }, '' }
      return
    end
    while widths.sum > budget
      i = widths.index(widths.max)
      widths[i] -= 1
    end
    data.each do |row|
      cells = row.each_with_index.map { |v, i| wrap(v, widths[i]) }
      cells.map(&:size).max.times do |line|
        puts cells.each_with_index.map { |cell, i|
          part = cell[line] || ''
          part + ' ' * (widths[i] - width(part))
        }.join('  ').rstrip
      end
    end
  end
end
