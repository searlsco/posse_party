class NotificationMailer < ApplicationMailer
  def notify
    return if params[:admin_only] && !params[:user].admin?

    @message = params[:message]
    mail(
      to: params[:user].email,
      subject: params[:subject].presence || "POSSE Party [#{Rails.env}]"
    )
  end
end
