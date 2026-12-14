namespace :questions do
  desc "Add the questions in db/questions.yml that the database doesn't have yet"
  task sync: :environment do
    added = Question.add_new_suggestions
    added.group_by(&:category).each { |category, questions| puts "#{category}: #{questions.size}" }
    puts "Added #{added.size} questions. #{Question.count} in all."
  end
end
