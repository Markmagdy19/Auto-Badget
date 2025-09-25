# Auto-Budget: System Architecture

This document outlines the system architecture for the "Auto-Budget" personal finance application. It describes the components and the flow of data between them.

## Core Components

1.  **Flutter Frontend:** The user-facing mobile application for iOS and Android. It's responsible for displaying data, handling user interactions, and communicating with the backend.
2.  **n8n Backend:** The low-code workflow automation engine that serves as the application's backend. It handles business logic, including transaction processing, categorization, and budget monitoring.
3.  **Plaid Integration:** A third-party service that provides secure access to users' bank account and transaction data.
4.  **PostgreSQL Database:** The primary data store for all application data, including users, transactions, budgets, and categories.
5.  **Firebase Cloud Messaging (FCM):** A service for sending push notifications to the Flutter app.

## Data Flow & Communication

Here is the step-by-step flow of data and interactions within the system:

### 1. User Onboarding & Account Linking

-   **Flutter App -> Plaid:** The user initiates the account linking process from the Flutter app using the Plaid Link SDK.
-   **Plaid -> Flutter App:** Upon successful linking, Plaid returns a `public_token`.
-   **Flutter App -> n8n API:** The Flutter app sends the `public_token` along with user information to a secure n8n webhook endpoint.
-   **n8n Workflow -> Plaid:** The n8n workflow exchanges the `public_token` for an `access_token` and `item_id`, which are required for making API calls to Plaid on behalf of the user.
-   **n8n Workflow -> PostgreSQL:** The `access_token`, `item_id`, and user details are securely stored in the `users` and `accounts` tables in the PostgreSQL database.

### 2. Transaction Ingestion & Processing

-   **Plaid -> n8n Webhook:** Plaid sends a webhook notification to n8n whenever new transactions are available for a user (a "sync" event).
-   **n8n Workflow -> Plaid API:** The n8n workflow receives the webhook, retrieves the relevant `access_token` from the database, and fetches the new transactions from Plaid's `/transactions/get` endpoint.
-   **n8n Workflow (Categorization Engine):**
    -   For each transaction, the workflow checks a "merchant rules" table (or a simple key-value store within n8n's static data) to see if the merchant has been categorized before.
    -   If a rule exists, the transaction is automatically assigned the corresponding category.
    -   If no rule exists, the transaction is marked as "Uncategorized."
-   **n8n Workflow -> PostgreSQL:** The processed transactions are saved to the `transactions` table in the database.

### 3. Data Retrieval for the App

-   **Flutter App -> n8n API:** The Flutter app makes authenticated API calls to n8n endpoints to fetch data. For example:
    -   `GET /transactions?user_id=<user_id>`
    -   `GET /budgets?user_id=<user_id>`
    -   `GET /spending-summary?user_id=<user_id>&period=monthly`
-   **n8n API -> PostgreSQL:** The n8n workflow queries the PostgreSQL database to retrieve the requested data.
-   **n8n API -> Flutter App:** The data is returned to the Flutter app in JSON format.

### 4. Budget Monitoring and Alerts

-   **n8n Scheduled Workflow:** A workflow is scheduled to run periodically (e.g., every hour or once a day).
-   **n8n Workflow -> PostgreSQL:**
    -   The workflow queries the `budgets` table to get the monthly budget for each category for each user.
    -   It then aggregates the total spending from the `transactions` table for the current month for each of those categories.
-   **n8n Workflow (Logic):** It compares the total spending against the budget limit (e.g., 80%).
-   **n8n Workflow -> Firebase Cloud Messaging (FCM):** If a budget threshold is exceeded, the workflow constructs a notification payload and sends it to the user's device via FCM.

## High-Level Diagram

```
[Flutter App] <--> [n8n API] <--> [PostgreSQL DB]
      |                 ^
      |                 |
      v                 | (Webhook)
[Plaid Link] ----> [Plaid API]
      |                 ^
      |                 |
      +-----> [n8n Budget Monitor] -> [FCM] -> [User Device]
```
This architecture decouples the frontend from the core business logic, allowing for flexible and scalable development. The heavy lifting of data processing is offloaded to n8n, which is well-suited for this type of workflow-based automation.