
require "test_helper"

class ExportarListaJobTest < ActiveJob::TestCase
  setup do
    @lista = Minitest::Mock.new
  end

  test "utiliza la cola descargar_taxa" do
    assert_equal "descargar_taxa", ExportarListaJob.queue_name
  end

  test "exporta correctamente a Excel" do
    @lista.expect(:to_excel, { estatus: true }, [{ region: true }])

    Lista.stub(:find, @lista) do
      ExportarListaJob.new.perform(123, "xlsx", { "region" => true })
    end

    assert_mock @lista  end

  test "exporta correctamente a PDF" do
    @lista.expect(:to_pdf, { estatus: true }, [{ fecha: "2026-11-18" }])

    Lista.stub(:find, @lista) do
      ExportarListaJob.new.perform(123, "pdf", { "fecha" => "2026-11-18" })
    end

    assert_mock @lista
  end

  test "rechaza formatos no soportados" do
    Lista.stub(:find, @lista) do
      assert_raises(ArgumentError) do
        ExportarListaJob.new.perform(123, "docx")
      end
    end
  end
end

