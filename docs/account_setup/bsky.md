# Bluesky Account Setup

This guide walks through connecting your Bluesky account to POSSE Party so it can publish posts on your behalf.

## What POSSE Party Needs From You

- `Email` address for your Bluesky account
- `App Password` generated in your Bluesky account settings (POSSE Party uses this instead of your main password)

## How to Set Up Your Account

1. [Create an app password](#1-create-an-app-password)
2. [Add Bluesky to POSSE Party](#2-add-bluesky-to-posse-party)

### 1. Create an App Password

1. Sign in to Bluesky in a browser and open **Settings → [Privacy & security](https://bsky.app/settings/privacy-and-security)**. Click **App passwords**.

![Bluesky privacy and security settings with App passwords](../images/bsky-1.png)

2. Click **Add App Password**.

![Bluesky app passwords list](../images/bsky-2.png)

3. Give the app password a name like `POSSE Party`, then click **Next**.

![Bluesky add app password form](../images/bsky-3.png)

4. Copy this app password and take note of it.

![Bluesky app password details screen](../images/bsky-4.png)

### 2. Add Bluesky to POSSE Party

1. In POSSE Party, go to **Accounts** and click **Add Account**. Give the account a label and select **Bluesky** as the platform.

2. Under **Credentials for Bluesky**, enter:
    - `Email` to the email address associated with your Bluesky account
    - `App Password` to the app password you just generated

![POSSE Party Bluesky account credentials form](../images/bsky-5.png)

Once saved, POSSE Party will be able to publish crossposts to your Bluesky account using your site's feed and account settings.

## Enable automatic deletion on an existing account

1. In POSSE Party, open **Accounts** and select Bluesky. The app password you use to publish also works for deletion. Checking likes and reposts needs no extra permissions.
2. If sign-in fails, check the email address and [create a new app password](#1-create-an-app-password) for the same account. Replace **App Password** in POSSE Party.
3. Review **Preview by age**, enable **Automatic deletion** and click **Save Account**. POSSE Party checks that it can sign in before saving.

