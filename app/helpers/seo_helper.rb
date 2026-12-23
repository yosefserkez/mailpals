# What search engines, AI assistants and link previews read (shared/_meta_tags). The
# structured data says only what the page shows: no ratings, reviews or made-up counts.
module SeoHelper
  SUMMARY = "Private group newsletters for friends, families and teams. A club answers a few questions, then everyone gets one email with all the answers."

  # The page's one address: no query string and no trailing slash.
  def canonical_url
    "#{request.base_url}#{request.path.chomp("/").presence || "/"}"
  end

  # One JSON-LD block (schema.org) for the page's head.
  def structured_data(*items)
    json = { "@context" => "https://schema.org", "@graph" => items }.to_json
    tag.script(json_escape(json).html_safe, type: "application/ld+json")
  end

  def site_structured_data
    [
      { "@type" => "Organization", "@id" => "#{root_url}#organization", "name" => "MailPals", "url" => root_url,
        "logo" => "#{root_url}icon.png", "email" => "hi@mailpals.net" },
      { "@type" => "WebSite", "@id" => "#{root_url}#website", "name" => "MailPals", "url" => root_url,
        "publisher" => { "@id" => "#{root_url}#organization" } },
      { "@type" => "SoftwareApplication", "@id" => "#{root_url}#app", "name" => "MailPals", "url" => root_url,
        "description" => SUMMARY, "applicationCategory" => "CommunicationApplication", "operatingSystem" => "Any (web browser)",
        "isAccessibleForFree" => true, "offers" => { "@type" => "Offer", "price" => "0", "priceCurrency" => "USD" },
        "publisher" => { "@id" => "#{root_url}#organization" } }
    ]
  end

  def faq_structured_data(faqs)
    { "@type" => "FAQPage", "mainEntity" => faqs.map { |question, answer|
      { "@type" => "Question", "name" => question, "acceptedAnswer" => { "@type" => "Answer", "text" => answer } }
    } }
  end

  def question_pack_structured_data(pack)
    [
      { "@type" => "WebPage", "name" => pack.title, "description" => pack.description, "url" => question_pack_url(pack),
        "mainEntity" => { "@type" => "ItemList", "numberOfItems" => pack.prompts.size,
          "itemListElement" => pack.prompts.each.with_index(1).map { |prompt, position|
            { "@type" => "ListItem", "position" => position, "name" => prompt }
          } } },
      { "@type" => "BreadcrumbList", "itemListElement" => [
        { "@type" => "ListItem", "position" => 1, "name" => "Questions", "item" => question_packs_url },
        { "@type" => "ListItem", "position" => 2, "name" => pack.title, "item" => question_pack_url(pack) }
      ] }
    ]
  end

  def guide_structured_data(guide)
    publisher = { "@type" => "Organization", "name" => "MailPals", "url" => root_url }
    [
      { "@type" => "Article", "headline" => guide.title, "description" => guide.description, "url" => guide_url(guide),
        "datePublished" => guide.published_on.iso8601, "dateModified" => guide.updated_on.iso8601,
        "image" => image_url("share.png"), "author" => publisher, "publisher" => publisher },
      { "@type" => "BreadcrumbList", "itemListElement" => [
        { "@type" => "ListItem", "position" => 1, "name" => "Guides", "item" => guides_url },
        { "@type" => "ListItem", "position" => 2, "name" => guide.title, "item" => guide_url(guide) }
      ] }
    ]
  end
end
