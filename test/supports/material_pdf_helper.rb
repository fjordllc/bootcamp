# frozen_string_literal: true

module MaterialPdfHelper
  # ChromeのPDFと同じ形でリンク先を持つ、中身のない小さなPDF
  def material_pdf(pages:, destinations:)
    names = destinations.map { |name, page| "/#{name} [#{page + 2} 0 R /XYZ 0 0 0]" }.join(' ')
    kids = (1..pages).map { |page| "#{page + 2} 0 R" }.join(' ')
    objects = ["<< /Type /Catalog /Pages 2 0 R /Dests << #{names} >> >>", "<< /Type /Pages /Kids [#{kids}] /Count #{pages} >>"]
    objects += Array.new(pages) { '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] >>' }
    StringIO.new(pdf_file(objects))
  end

  private

  def pdf_file(objects)
    body = +"%PDF-1.4\n"
    offsets = objects.map.with_index(1) do |object, i|
      body.bytesize.tap { body << "#{i} 0 obj\n#{object}\nendobj\n" }
    end
    table = offsets.map { |offset| format("%010d 00000 n \n", offset) }.join
    "#{body}xref\n0 #{objects.size + 1}\n0000000000 65535 f \n#{table}" \
      "trailer\n<< /Size #{objects.size + 1} /Root 1 0 R >>\nstartxref\n#{body.bytesize}\n%%EOF\n"
  end
end
