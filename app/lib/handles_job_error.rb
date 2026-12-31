class HandlesJobError
  def initialize
    @notifies_admins = NotifiesAdmins.new(logger: SolidQueue.logger)
  end

  def call(job, error)
    subject = "POSSE Party Error: #{error&.message&.to_s&.truncate(60)}"
    body = <<~MSG
      { error_class: #{job.class.name}, args: #{job.arguments.inspect}, scheduled_at: #{job.scheduled_at}, job_id: #{job.job_id} }

      #{error.class}: #{error.message}
      #{error.backtrace&.join("\n")}
    MSG
    # Solid Queue runs one fetch at a time per feed and one scheduler job globally.
    @notifies_admins.call(
      subject:, body:, severity: "danger", badge: true, refs: build_refs(job),
      email_cooldown_key: (job.concurrency_key if job.is_a?(FetchFeedJob) || job.is_a?(CheckFeedsJob))
    )
    raise error
  end

  private

  def build_refs(job)
    case job
    when PublishCrosspostJob, FinishCrosspostJob
      crosspost_id = job.arguments&.first
      crosspost_id ? [{"model" => "Crosspost", "id" => crosspost_id}] : []
    when FetchFeedJob
      feed_id = job.arguments&.first
      feed_id ? [{"model" => "Feed", "id" => feed_id}] : []
    else
      []
    end
  end
end
