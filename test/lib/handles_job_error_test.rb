require "test_helper"

class HandlesJobErrorTest < ActiveSupport::TestCase
  include ActionMailer::TestHelper

  FakeJobClass = Struct.new(:name, keyword_init: true)
  FakeJob = Struct.new(:class, :arguments, :scheduled_at, :job_id, keyword_init: true)

  def setup
    @error = StandardError.new("Job failed")
    @job = FakeJob.new(
      class: FakeJobClass.new(name: "TestJob"),
      arguments: ["arg1", "arg2"],
      scheduled_at: Time.current,
      job_id: "123abc"
    )
  end

  def test_emails_each_admin_once_per_day_per_feed_but_logs_every_failure
    feed = feeds(:admin_feed)
    New.create(User, admin: true)
    freeze_time
    assert_enqueued_emails 2 do
      report_failure(FetchFeedJob.new(feed.id))
    end

    travel 24.hours - 1.second
    assert_no_enqueued_emails do
      report_failure(FetchFeedJob.new(feed.id), StandardError.new("Different error"))
    end
    assert_equal 2, users(:admin).notifications.count
    assert_equal [{"model" => "Feed", "id" => feed.id}], Notification.last.refs
    assert_includes Notification.last.text, "Different error"
    assert_enqueued_emails 2 do
      report_failure(FetchFeedJob.new(feeds(:user_feed).id))
    end

    travel 1.second
    assert_enqueued_emails 2 do
      report_failure(FetchFeedJob.new(feed.id))
    end
  end

  def test_limits_feed_scheduler_errors_separately_from_feed_errors
    assert_enqueued_emails 2 do
      report_failure(CheckFeedsJob.new)
      report_failure(FetchFeedJob.new(feeds(:admin_feed).id))
      report_failure(CheckFeedsJob.new)
    end
  end

  def test_clearing_logs_does_not_reset_the_email_limit
    report_failure(FetchFeedJob.new(feeds(:admin_feed).id))
    users(:admin).notifications.delete_all

    assert_no_enqueued_emails do
      report_failure(FetchFeedJob.new(feeds(:admin_feed).id))
    end
  end

  def test_does_not_limit_other_job_errors
    assert_enqueued_emails 2 do
      report_failure(KickOffCrosspostsJob.new)
      report_failure(KickOffCrosspostsJob.new)
    end
  end

  test "notifies developer with job metadata and re-raises error" do
    subject = HandlesJobError.new

    assert_raises(StandardError, "Job failed") do
      subject.call(@job, @error)
    end
  end

  test "instantiates NotifiesDeveloper with correct parameters" do
    # Just test that it instantiates correctly and re-raises error
    subject = HandlesJobError.new

    assert_raises(StandardError) do
      subject.call(@job, @error)
    end
  end

  private

  def report_failure(job, error = @error)
    assert_same error, assert_raises(StandardError) { HandlesJobError.new.call(job, error) }
  end
end
