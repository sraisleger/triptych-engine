module Triptych
  class CatalogController < ApplicationController
    # Collection dashboard: per-work variant/stem/locality rollup for gap
    # analysis. Read-only; all queries in Triptych::CatalogReport.
    def index
      report = Triptych::CatalogReport.call(scope: params[:scope])
      render html: Triptych::Views::Catalog.new(report: report).render_in(view_context), layout: false
    end
  end
end
