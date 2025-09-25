# Auto-Budget: n8n Workflow Design

This document describes the core n8n workflows that power the backend logic for the "Auto-Budget" application.

---

## Workflow 1: Transaction Ingestion & Categorization

This workflow is triggered by a webhook from Plaid, processes new transactions, categorizes them, and stores them in the database.

**Trigger:** Webhook Node
-   **URL:** n8n generates a unique webhook URL. This URL should be configured in your Plaid developer dashboard.
-   **Method:** `POST`
-   **Authentication:** Plaid webhooks can be verified using a JWT library in a Function node to ensure they are legitimate.

### Workflow Steps & Nodes:

1.  **Webhook Trigger (`Webhook`)**
    -   Receives the initial notification from Plaid (e.g., `{ "webhook_type": "TRANSACTIONS", "webhook_code": "SYNC_UPDATES_AVAILABLE", "item_id": "..." }`).

2.  **Extract Item ID (`Set`)**
    -   Extracts the `item_id` from the webhook body to know which user's account needs updating.
    -   `item_id`: `{{ $json.body.item_id }}`

3.  **Get Access Token from DB (`Postgres`)**
    -   **Operation:** `Execute Query`
    -   **Query:** `SELECT a.access_token, a.user_id, u.id AS user_pk FROM accounts a JOIN users u ON a.user_id = u.id WHERE a.plaid_item_id = '{{ $json.item_id }}' LIMIT 1;`
    -   This retrieves the necessary `access_token` and internal `user_id` to call the Plaid API and associate the transaction correctly.

4.  **Fetch Transactions from Plaid (`HTTP Request`)**
    -   **URL:** `https://development.plaid.com/transactions/get` (or production URL)
    -   **Method:** `POST`
    -   **Body (JSON):**
        ```json
        {
          "client_id": "{{ $credentials.plaid.clientId }}",
          "secret": "{{ $credentials.plaid.secret }}",
          "access_token": "{{ $node['Get Access Token from DB'].json.access_token }}",
          "start_date": "...", // e.g., 30 days ago
          "end_date": "..."    // today
        }
        ```
    -   This fetches the latest transactions for the user.

5.  **Loop Over Transactions (`Split in Batches`)**
    -   **Batch Size:** 1
    -   This node splits the array of transactions into individual items, allowing us to process them one by one.

6.  **Check for Existing Transaction (`Postgres`)**
    -   **Operation:** `Execute Query`
    -   **Query:** `SELECT id FROM transactions WHERE plaid_transaction_id = '{{ $json.transaction_id }}' LIMIT 1;`
    -   This prevents duplicate entries.

7.  **If Transaction is New (`IF`)**
    -   **Condition:** Checks if the previous query returned an empty result.
    -   Connects the "true" branch to the categorization logic.

8.  **Get Categorization Rule (`Postgres`)**
    -   **Operation:** `Execute Query`
    -   **Query:** `SELECT category_id FROM merchant_category_rules WHERE user_id = '{{ $node['Get Access Token from DB'].json.user_pk }}' AND merchant_name = '{{ $json.merchant_name }}' LIMIT 1;`
    -   Tries to find a pre-existing rule for the merchant.

9.  **Set Category ID (`IF`)**
    -   **Condition:** Checks if a `category_id` was found in the previous step.
    -   **True:** Sets `category_id` from the rule.
    -   **False:** Sets `category_id` to `null` (or a specific ID for "Uncategorized").

10. **Insert Transaction into DB (`Postgres`)**
    -   **Operation:** `Insert`
    -   **Table:** `transactions`
    -   **Columns:** Maps the data from the Plaid transaction (`plaid_transaction_id`, `amount`, etc.), the `account_id` (retrieved earlier), and the determined `category_id` to the corresponding columns in the `transactions` table.

---

## Workflow 2: Budget Monitoring & Alerts

This workflow runs on a schedule, checks if any user has exceeded their budget thresholds, and sends notifications.

**Trigger:** Cron Job Node
-   **Schedule:** Runs periodically (e.g., `0 * * * *` for once every hour).

### Workflow Steps & Nodes:

1.  **Cron Job Trigger (`Cron`)**
    -   Initiates the workflow on the defined schedule.

2.  **Get All Active Budgets (`Postgres`)**
    -   **Operation:** `Execute Query`
    -   **Query:**
        ```sql
        SELECT
            b.user_id,
            u.fcm_token,
            b.category_id,
            c.name as category_name,
            b.amount as budget_amount
        FROM budgets b
        JOIN users u ON b.user_id = u.id
        JOIN categories c ON b.category_id = c.id
        WHERE b.month = date_trunc('month', current_date);
        ```
    -   This fetches all budgets set for the current month, along with the user's FCM token for notifications.

3.  **Loop Over Budgets (`Split in Batches`)**
    -   **Batch Size:** 1
    -   Processes each budget entry individually.

4.  **Calculate Current Month's Spending (`Postgres`)**
    -   **Operation:** `Execute Query`
    -   **Query:**
        ```sql
        SELECT COALESCE(SUM(amount), 0) as total_spent
        FROM transactions
        WHERE user_id = {{ $json.user_id }}
          AND category_id = {{ $json.category_id }}
          AND date >= date_trunc('month', current_date);
        ```
    -   This calculates the total spending for the user in that category for the current month. Using `COALESCE` handles cases with zero spending.

5.  **Check Budget Threshold (`IF`)**
    -   **Condition:** `{{ parseFloat($node["Calculate Current Month's Spending"].json.total_spent) >= parseFloat($json.budget_amount) * 0.8 }}`
    -   This checks if the spending is at or above 80% of the budget. It should also include logic to ensure a notification for a specific budget is only sent once per month (e.g., by writing a log to another table).

6.  **Construct Notification (`Function`)**
    -   Creates the payload for the push notification.
    -   **Code:**
        ```javascript
        const budgetAmount = parseFloat($json.budget_amount).toFixed(2);
        const totalSpent = parseFloat($node["Calculate Current Month's Spending"].json.total_spent).toFixed(2);
        const categoryName = $json.category_name;

        item.notification = {
          token: $json.fcm_token,
          notification: {
            title: "Budget Alert!",
            body: `You've spent $${totalSpent} of your $${budgetAmount} budget for ${categoryName}.`
          }
        };

        return item;
        ```

7.  **Send Push Notification (`Firebase Cloud Messaging`)**
    -   **Authentication:** Connect your Firebase project credentials.
    -   **Payload:** Uses the `item.notification` object created in the previous step to send the notification.
    -   This node would need to be a community node or a custom HTTP request formatted for the FCM API.