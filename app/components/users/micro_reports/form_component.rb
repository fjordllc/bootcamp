# frozen_string_literal: true

class Users::MicroReports::FormComponent < ViewComponent::Base
  def initialize(user:, micro_report: nil, timeline: false)
    @user = user
    @micro_report = micro_report || user.micro_reports.build
    @timeline = timeline
  end
end
