# The public guides at /guides. Each has a view in app/views/guides. A new one goes here
# and in public/llms.txt; the sitemap, the index and the front page read this list.
class Guide < Data.define(:slug, :title, :description, :published_on, :updated_on)
  ALL = [
    new(slug: "letterloop-alternatives",
        title: "Letterloop alternatives: MailPals, TogetherLetters, Letter Club and DearAll",
        description: "Five ways to run a private group newsletter, compared on price, group size, schedule, photos and apps. With links to the sources.",
        published_on: Date.new(2026, 12, 16), updated_on: Date.new(2026, 12, 23)),
    new(slug: "family-newsletter-questions",
        title: "40 questions for a family newsletter",
        description: "Questions to ask in a family newsletter: this week's news, childhood stories, recipes, questions for grandparents and ones kids can answer.",
        published_on: Date.new(2026, 12, 16), updated_on: Date.new(2026, 12, 16)),
    new(slug: "start-a-group-newsletter",
        title: "How to start a group newsletter with friends",
        description: "How to start a newsletter that your friends write together: who to ask, how often to send it, what to ask, and how to keep it going.",
        published_on: Date.new(2026, 12, 16), updated_on: Date.new(2026, 12, 16))
  ].freeze

  def self.all = ALL

  def self.find(slug)
    ALL.find { |guide| guide.slug == slug } || raise(ActiveRecord::RecordNotFound, "No guide called #{slug.inspect}")
  end

  def to_param = slug

  def template = slug.underscore
end
