# Threads Account Setup

This guide walks through connecting your Threads account to POSSE Party so it can publish posts on your behalf.

Before you start, make sure you’ve created a Meta app with the Threads use case enabled by following [Meta app setup guide](/docs/account_setup/meta.md), then return here.

## What POSSE Party Needs From You

- `Access Token` generated for your Threads user via the Threads use case

Already publishing to Threads? [Grant permission to delete old crossposts](#enable-automatic-deletion-on-an-existing-account).

## How to Set Up Your Account

1. [Enable Threads permissions for testing](#1-enable-threads-permissions-for-testing)
2. [Find your Threads app credentials](#2-find-your-threads-app-credentials)
3. [Add and approve a Threads tester](#3-add-and-approve-a-threads-tester)
4. [Generate a test user access token](#4-generate-a-test-user-access-token)
5. [Add Threads to POSSE Party](#5-add-threads-to-posse-party)

### 1. Enable Threads Permissions for Testing

1. From the dashboard, click **Customize the Access the Threads API use case**.

![Meta app dashboard ready for platform configuration](../images/meta-13.png)


2. Under **threads_content_publish**, click **+ Add**.

   For automatic deletion, also add `threads_delete`. If you set a likes or reposts threshold, add `threads_manage_insights` too. Clearing both thresholds only removes the need for insights.

![Meta app dashboard with customize link for Access the Threads API](../images/threads-1.png)

3. After a short wait, confirm both **threads_basic** and **threads_content_publish** say **Ready for testing**.

![Permissions list with threads_content_publish add button](../images/threads-2.png)

### 2. Find Your Threads App Credentials

1. Within the **Customize use case** page, click **Settings**.

![Threads use case customize page with Settings tab](../images/threads-3.png)

2. Note your **Threads App ID**, then click **Show** next to **Threads app secret** and take note of it.

![Threads app settings with App ID and App Secret](../images/threads-4.png)

If you use the [manual authorisation steps](#request-the-permissions-explicitly), use a redirect URI on a domain you control.


### 3. Add and Approve a Threads Tester

1. In the Threads use case settings, scroll to the bottom and click **Add or Remove Threads Testers**.

![Add or Remove Threads Testers link](../images/threads-5.png)

2. Click **Add People**.

![Threads testers page with Add People](../images/threads-6.png)

3. Choose **Threads Tester**.

![Role selection showing Threads Tester](../images/threads-7.png)

4. Enter the Threads username you want to authorize for this app, then click **Add**.

![Add Threads tester username form](../images/threads-8.png)

The Threads tester will appear as **Pending**.

![Tester added and showing pending status](../images/threads-10.png)

5. In another window or from a mobile device, have the user log into Threads and visit **Account settings** and click **Website permissions**.

![Threads account settings entry point](../images/threads-11.png)

6. Click **Invites**.

![Website permissions screen](../images/threads-12.png)

7. Click **Accept**.

![Invites screen](../images/threads-13.png)

8. Click **Accept** again on the confirmation dialog, then return to the app dashboard in Meta for Developers.

![Invite acceptance confirmation](../images/threads-14.png)

9. The Threads user should no longer appear as **Pending** in the **App Roles** screen.

![Meta dashboard after returning from invite acceptance](../images/threads-15.png)

### 4. Generate a Test User Access Token

1. Back in the Threads use case screen's **Settings** tab, scroll to the **User Token Generator** panel, and click **Generate Access Token** next to your user.

![Threads testers list in settings](../images/threads-16.png)

2. This brings up a consent screen requiring you to be authenticated as the test user. Ensure you're logged in as the same user and click **Continue**.

![OAuth consent screen for generating a Threads test token](../images/threads-17.png)

3. Check **I understand**, then copy the generated access token.

![Generated access token screen with I understand checkbox](../images/threads-18.png)

### 5. Add Threads to POSSE Party

1. In POSSE Party, go to **Accounts** and click **Add Account**. Give the account a label and select **Threads** as the platform.

![POSSE Party Add Account form](../images/threads-19.png)

2. Paste the access token into `Access Token`, then click **Create account**.

![POSSE Party create account screen with Threads selected](../images/threads-20.png)

Once saved, POSSE Party will be able to publish crossposts to your Threads account using your site's feed and account settings.

## Enable automatic deletion on an existing account

**Ready for testing** means your app can ask for a permission. Your Threads account still has to grant it. If POSSE Party says “Your Threads token is missing threads_delete”, the **User Token Generator** may have issued another publishing token without deletion access. Refreshing it keeps the same permissions.

1. In [Meta for Developers](https://developers.facebook.com/apps/), open the same app and choose **Use cases → Customise → Access the Threads API → Permissions and features**.
2. Keep `threads_basic` and `threads_content_publish`. Add [`threads_delete`](https://developers.facebook.com/documentation/threads/posts/delete-posts/) and, if you use either the likes or reposts threshold, [`threads_manage_insights`](https://developers.facebook.com/documentation/threads/insights).
3. Open [Graph API Explorer](https://developers.facebook.com/tools/explorer/), select your app and switch the API host to Threads. If you can select all the permissions from step 2, select them, click **Generate Threads Access Token** and approve access as the same Threads tester. Copy the short-lived token and [exchange it for a long-lived token](#get-a-long-lived-token).
4. If the Explorer doesn't offer `threads_delete` or the token still lacks it, request the permissions explicitly using the steps below.

### Request the permissions explicitly

1. Open **Settings** in the Threads use case. Under **Valid OAuth Redirect URIs**, add an HTTPS URL on a domain you control, such as `https://YOUR_HOST/threads/callback`. Save it and check whether Meta added a trailing slash.
2. Copy the following [authorisation URL](https://developers.facebook.com/docs/threads/get-started/get-access-tokens-and-permissions/) into your browser. Replace `THREADS_APP_ID` with your **Threads App ID** and `YOUR_HOST` with your hostname. Match the saved redirect URI exactly. For age alone, remove `,threads_manage_insights`.

```text
https://threads.com/oauth/authorize?client_id=THREADS_APP_ID&redirect_uri=https%3A%2F%2FYOUR_HOST%2Fthreads%2Fcallback&response_type=code&scope=threads_basic,threads_content_publish,threads_delete,threads_manage_insights
```

3. Sign in as the Threads tester who publishes the crossposts and approve the requested access. **This is where you grant the new permission.**
4. The callback page may show a 404. Copy only the `code` value from the address bar, stopping before any `&` or `#_`. Keep the URL and code private.
5. In a private terminal, replace the app ID and redirect URI below. Run the commands one at a time. Paste the **Threads app secret** from Settings and the code at the hidden prompts. Use the plain HTTPS URL for the redirect URI.

```sh
printf 'Threads app secret: ' && read -rs THREADS_SECRET && echo
printf 'Authorisation code: ' && read -rs THREADS_CODE && echo
curl -sS https://graph.threads.com/oauth/access_token --config - <<EOF
data-urlencode = "client_id=THREADS_APP_ID"
data-urlencode = "client_secret=$THREADS_SECRET"
data-urlencode = "grant_type=authorization_code"
data-urlencode = "redirect_uri=https://YOUR_HOST/threads/callback"
data-urlencode = "code=$THREADS_CODE"
EOF
```

Copy the `access_token` value from the response. It expires in an hour.

### Get a long-lived token

Use [Meta’s token exchange](https://developers.facebook.com/documentation/threads/get-started/long-lived-tokens) to get a token POSSE Party can refresh. In a private terminal, run the first line if you haven't already entered the **Threads app secret** in this session. Paste the short-lived token at the second prompt.

```sh
printf 'Threads app secret: ' && read -rs THREADS_SECRET && echo
printf 'Short-lived access token: ' && read -rs THREADS_TOKEN && echo
curl -sS --get https://graph.threads.com/access_token --config - <<EOF
data-urlencode = "grant_type=th_exchange_token"
data-urlencode = "client_secret=$THREADS_SECRET"
data-urlencode = "access_token=$THREADS_TOKEN"
EOF
unset THREADS_SECRET THREADS_CODE THREADS_TOKEN
```

In POSSE Party, open **Accounts → Threads** and replace **Access Token** with the new `access_token` from this last response. Review the age preview, enable **Automatic deletion** and click **Save Account**. POSSE Party checks the token before saving. The app secret stays out of POSSE Party.
