# frozen_string_literal: true

# 追加や削除で番号がずれただけのものを除き、並び替えられたIDを求める。
module CurriculumDiff::Order
  module_function

  def moved(before, after)
    old_ids = before & after
    new_ids = after & before
    return [] if old_ids == new_ids

    diff = Diffy::Diff.new(old_ids.map { |id| "#{id}\n" }.join, new_ids.map { |id| "#{id}\n" }.join)
    diff.select { |line| line.start_with?('+') }.map { |line| line.delete_prefix('+').to_i }
  end
end
