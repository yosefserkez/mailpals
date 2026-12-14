# Every answer from the club's sent issues, newest issue first. Filters narrow it to one
# member (what Bob said over two years, in one place) and/or one section (every One
# Good Thing).
module Clubs
  class AnswersController < ApplicationController
    layout "club"
    PER_PAGE = 10

    def index
      @club = Club.find(params[:club_id])
      authorize! @club, to: :show?
      scrapbook = Scrapbook.new(@club, @club.membership(current_user))

      # Only members the viewer can see and who have answered, so a hidden member can't
      # be picked by id.
      @members = Member.where(id: scrapbook.answers.distinct.select(:member_id)).order(:display_name).to_a
      @picked = @members.find { |member| member.id.to_s == params[:member_id].to_s }
      @sections = scrapbook.answers.distinct.pluck("issue_questions.section")
                           .sort_by { |section| Club.sections.index(section.to_sym) || 99 }
      @section = @sections.find { |section| section == params[:section] }

      @page = [ params[:page].to_i, 1 ].max
      answers = scrapbook.answers(member: @picked)
      answers = answers.where(issue_questions: { section: @section }) if @section
      issues = scrapbook.sent_issues.where(id: answers.select("issue_questions.issue_id"))
                        .order(sent_at: :desc, id: :desc)
                        .offset((@page - 1) * PER_PAGE).limit(PER_PAGE + 1).to_a
      @more = issues.size > PER_PAGE
      @issues = issues.first(PER_PAGE)
      @answers_by_issue = answers.where(issue_questions: { issue_id: @issues.map(&:id) })
                                 .includes(:member, :issue_question, images_attachments: { blob: { variant_records: { image_attachment: :blob } } })
                                 .order(:issue_question_id, :id)
                                 .group_by { |answer| answer.issue_question.issue_id }
    end
  end
end
