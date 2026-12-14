module NavigationHelper
    def clubs_page?
        @club.present? && !@club.new_record? || @clubs.present?
    end

    private

    def current_action
        action
    end

    def current_active_page
        "#{controller_path}##{action_name}"
    end
end
