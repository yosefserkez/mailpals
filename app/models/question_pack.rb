# A list of questions for one kind of club (db/question_packs.yml): a public page at
# /questions/:slug, and what a new club's first issues ask when it starts from one.
class QuestionPack < Data.define(:slug, :title, :link, :description, :updated_on, :groups, :intro, :tips, :guide)
  FILE = Rails.root.join("db/question_packs.yml")

  def initialize(intro: nil, tips: [], guide: nil, **) = super

  ALL = YAML.load_file(FILE, permitted_classes: [ Date ]).map { |slug, pack| new(slug:, **pack.symbolize_keys) }.freeze

  def self.all = ALL

  # The packs with their own page. The family pack's page is a guide.
  def self.published = ALL.reject(&:guide)

  # The pack a slug from a URL or a form names, or nil: the allowlist for ?questions=.
  def self.[](slug) = ALL.find { |pack| pack.slug == slug }

  def self.find(slug)
    published.find { |pack| pack.slug == slug } || raise(ActiveRecord::RecordNotFound, "No question pack called #{slug.inspect}")
  end

  def to_param = slug

  def prompts = groups.values.flatten

  # Picks questions as IssueQuestion attributes. They come from the pack itself, so one the
  # questions table doesn't have yet works too.
  def draw(count, except: [])
    categories = Question.suggestions.flat_map { |category, prompts| prompts.map { |prompt| [ prompt, category ] } }.to_h
    (prompts - except).sample(count).map { |prompt| { prompt:, category: categories[prompt], asked_by: "MailPals" } }
  end
end
