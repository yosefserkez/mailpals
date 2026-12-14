# Account settings: links to change the email, the password and the signed-in devices.
class AccountsController < ApplicationController
  def show
    authorize! current_user, to: :show?
  end
end
