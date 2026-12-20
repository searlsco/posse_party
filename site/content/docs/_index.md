---
title: Get started
description: Connect your feed, set up a social account, and preview your first crosspost with POSSE Party.
---

# Your first crosspost

Start with one feed and one social account. You can see exactly what POSSE Party will send before you turn on automatic publishing.

## 1. Run POSSE Party

You’ll need a Linux server with Docker and Docker Compose v2. Pick a hostname for POSSE Party, like `party.example.com`, and point its DNS record to your server. Your website can stay right where it is.

Follow the [Docker deployment guide](/docs/deploy/#one-time-setup-curl-and-go), replacing `your.domain.or.ip` with your hostname. Open the address printed by the installer and **register the first account right away**. That account becomes the administrator. After that, people need an invitation to join.

Already have an invitation? Use it to sign up on your friend’s server and start here.

## 2. Add your feed

Go to **Feeds → Add Feed**. Give it a name and paste the URL of your site’s RSS or Atom feed. Leave **Active** and **Automatically create crossposts** checked and save.

Wait for your existing entries to show up under **Posts**. POSSE Party skips those entries on the first import, so you won’t suddenly share your whole archive.

## 3. Connect an account

Pick a destination for your first post. If you use Bluesky, all you need is your email address and an app password. Some other networks require a developer account and a few more steps.

{{< platforms >}}

For Threads, Instagram or Facebook Pages, [create a Meta developer app](/docs/account_setup/meta/) first. You can use the same app for all three.

As you add the account, check **Manually publish crossposts** so you can review the first one. Leave **Manually create crossposts** unchecked so POSSE Party prepares it for you.

## 4. Publish something

Post something new on your own site. Once it’s in your feed and POSSE Party has picked it up, open **Posts** and select the crosspost for your account. Check the preview, then choose **Trigger publish** when you’re ready to share it.

Happy with the result? Edit the account and uncheck **Manually publish crossposts** to let POSSE Party publish automatically. Check for any other ready posts first. You can pause automatic publishing across accounts with **Enable automated syndication** on the Accounts page.

## Make it yours

- [Set a format for each account](/docs/format-string/) to share a title, a summary, a link or the full text.
- [Customize individual Atom entries](/docs/feed/) to include media, change the wording or skip a network for a particular post.
- [Configure email](/docs/mail/) for login links, token renewals and error reports.
