# Auto-Budget: Security & Scalability Best Practices

This document outlines recommended best practices for securing the Auto-Budget application and ensuring its architecture can scale effectively.

---

## 1. Security

### API Security

-   **Use HTTPS:** All communication between the Flutter app and n8n must be over HTTPS to encrypt data in transit.
-   **API Key Authentication:** Secure your n8n webhooks and APIs. Do not expose them publicly.
    -   In the n8n Webhook node, under "Security", choose "Header Auth".
    -   The Flutter app should send a secret API key in the `Authorization` header with every request.
    -   Store this API key securely in the Flutter app using `flutter_secure_storage`, not in plain text in your Dart code.
-   **Validate Plaid Webhooks:** Use a Function node in n8n to verify the `X-Plaid-Signature` header on incoming webhooks to ensure they originate from Plaid. This prevents spoofing.
-   **Input Validation:** In your n8n workflows, always validate incoming data from the app (e.g., user IDs, transaction IDs) to ensure it is in the expected format before using it in database queries. This helps prevent injection attacks.

### Data Protection

-   **Encrypt Sensitive Data at Rest:** The `access_token` for Plaid is highly sensitive. It should be encrypted before being stored in the PostgreSQL database. Use a library like `pgaes` or a dedicated encryption service (e.g., HashiCorp Vault) to manage encryption keys.
-   **Principle of Least Privilege:**
    -   The database user configured in n8n should only have the minimum necessary permissions (e.g., `SELECT`, `INSERT`, `UPDATE` on specific tables). It should not have `DROP` or `ALTER` privileges.
    -   API endpoints should be scoped. An API key for fetching transactions should not have permission to delete a user.
-   **Firebase Security Rules:** If you use Firebase for more than just FCM (e.g., Firestore or Realtime Database), configure strong security rules to ensure users can only access their own data.

### Flutter App Security

-   **Code Obfuscation:** Use Flutter's `--obfuscate` flag when building your app for release. This makes it harder for attackers to reverse-engineer your code.
-   **Device-level Security:** Encourage users to secure their devices with a PIN, fingerprint, or face ID. You can use the `local_auth` package to require biometric authentication before the app can be opened.

---

## 2. Scalability

### n8n Workflow Design

-   **Asynchronous Processing:** For long-running tasks, use n8n's ability to connect to a message queue like RabbitMQ or Redis. For example, the initial, large transaction sync from Plaid could be offloaded to a separate, dedicated workflow to avoid tying up the main webhook receiver.
-   **Error Handling and Retries:** Build robust error handling into every n8n workflow. Use the "Error Trigger" to catch unexpected failures. For transient issues (like a temporary network failure), configure nodes to automatically retry.
-   **Static Data vs. Database:** For the merchant-to-category rules, using a database table (`merchant_category_rules`) is more scalable than using n8n's internal static data, especially as the number of rules grows. It also allows you to manage these rules more easily.
-   **Optimize Queries:** Ensure your n8n workflows use efficient SQL queries. The queries in the design are simple, but as you add more features, ensure you are using appropriate indexes on your database tables (especially on foreign keys like `user_id`, `category_id`, and `plaid_transaction_id`).

### Database Scalability

-   **Connection Pooling:** Ensure your PostgreSQL instance is configured with an adequate connection pool to handle concurrent requests from n8n's executions. If you are self-hosting, tools like PgBouncer can be very effective.
-   **Indexing:** As mentioned above, create indexes on frequently queried columns. The `PRIMARY KEY` and `FOREIGN KEY` constraints will create some indexes automatically, but you should add them to columns used in `WHERE` clauses, such as `users.firebase_uid`, `transactions.date`, and `merchant_category_rules.merchant_name`.
-   **Read Replicas:** If your application becomes read-heavy (many users fetching and viewing data), you can introduce a PostgreSQL read replica. Your n8n workflows for data retrieval can be pointed to the replica to reduce the load on the primary database.

### General Architecture

-   **Stateless API:** Keep your n8n API workflows stateless. All necessary state should be stored in the database. This allows you to run multiple instances of n8n behind a load balancer for high availability and horizontal scaling.
-   **Monitoring and Logging:** Set up monitoring for your n8n instance, database, and Plaid integration. Log important events and errors so you can proactively identify and resolve issues. n8n has built-in execution logs, but for production, you may want to export these to a dedicated logging service (e.g., Datadog, Grafana Loki).