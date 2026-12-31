require "test_helper"

class NotifiesAdminsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  def setup
    @user = users(:admin)
    @subject = NotifiesAdmins.new
  end

  def test_each_admin_receives_only_their_own_notification
    other_admin = New.create(User, admin: true)

    perform_enqueued_jobs do
      @subject.call(subject: "S", body: "B")
    end

    assert_equal [[@user.email], [other_admin.email]].sort, ActionMailer::Base.deliveries.map(&:to).sort
    mail = ActionMailer::Base.deliveries.first
    assert_includes mail.body.decoded, "/logs/#{User.find_by!(email: mail.to.first).notifications.sole.id}"
  end

  def test_skips_queued_email_if_the_recipient_is_no_longer_an_admin
    @subject.call(subject: "S", body: "B")
    @user.update!(admin: false)

    perform_enqueued_jobs

    assert_empty ActionMailer::Base.deliveries
  end

  test "sends email and creates notifications for admins" do
    perform_enqueued_jobs do
      @subject.call(subject: "S", body: "B", severity: "warn", badge: true)
    end

    assert_equal 1, ActionMailer::Base.deliveries.size
    assert_equal 1, Notification.count
    m = Notification.last
    assert_equal @user.id, m.user_id
    assert_equal "S", m.title
    assert_equal "warn", m.severity
    assert_includes m.text, "B"
    assert_equal true, m.badge
  end
end
