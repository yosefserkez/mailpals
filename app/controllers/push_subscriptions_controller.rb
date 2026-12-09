# The push Stimulus controller calls this when a member turns phone nudges on or off on
# a device. It sends the browser's PushSubscription JSON.
class PushSubscriptionsController < ApplicationController
  throttle only: :create, to: 20, within: 1.hour, per: :user

  def create
    subscription = PushSubscription.find_or_initialize_by(endpoint: subscription_params[:endpoint])
    # The device may have been signed in to another account before. It moves to this one.
    subscription.assign_attributes(
      user: current_user,
      p256dh_key: subscription_params.dig(:keys, :p256dh),
      auth_key: subscription_params.dig(:keys, :auth),
      user_agent: request.user_agent.to_s.first(255)
    )
    authorize! subscription

    if subscription.save
      subscription.touch unless subscription.previously_new_record?
      head :created
    else
      render json: { errors: subscription.errors.full_messages }, status: :unprocessable_entity
    end
  end

  def destroy
    subscription = current_user.push_subscriptions.find_by(endpoint: params.require(:endpoint))
    if subscription
      authorize! subscription
      subscription.destroy
    end
    head :no_content
  end

  private

  def subscription_params
    params.require(:push_subscription).permit(:endpoint, keys: [ :p256dh, :auth ])
  end
end
