xml.instruct!
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  xml.url { xml.loc root_url }
  xml.url { xml.loc group_letter_url }
  xml.url do
    xml.loc guides_url
    xml.lastmod @guides.map(&:updated_on).max.iso8601
  end
  @guides.each do |guide|
    xml.url do
      xml.loc guide_url(guide)
      xml.lastmod guide.updated_on.iso8601
    end
  end
  xml.url do
    xml.loc question_packs_url
    xml.lastmod @packs.map(&:updated_on).max.iso8601
  end
  @packs.each do |pack|
    xml.url do
      xml.loc question_pack_url(pack)
      xml.lastmod pack.updated_on.iso8601
    end
  end
end
