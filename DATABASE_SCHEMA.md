# Auto-Budget: Database Schema (PostgreSQL)

This document defines the database schema for the "Auto-Budget" application. The schema is designed for a PostgreSQL database and includes tables for managing users, accounts, categories, transactions, and budgets.

---

### Table: `users`

Stores information about the application's users.

| Column Name   | Data Type     | Constraints              | Description                                                                                             |
|---------------|---------------|--------------------------|---------------------------------------------------------------------------------------------------------|
| `id`          | `SERIAL`      | `PRIMARY KEY`            | Unique identifier for the user.                                                                         |
| `firebase_uid`| `VARCHAR(255)`| `UNIQUE`, `NOT NULL`     | The unique ID provided by Firebase Authentication. Used to link app users to database records.         |
| `email`       | `VARCHAR(255)`| `UNIQUE`, `NOT NULL`     | User's email address.                                                                                   |
| `created_at`  | `TIMESTAMPTZ` | `DEFAULT now()`          | Timestamp of when the user was created.                                                                 |
| `fcm_token`   | `TEXT`        |                          | The Firebase Cloud Messaging token for sending push notifications. This should be updated on app launch. |

---

### Table: `accounts`

Stores information about the financial accounts linked by users via Plaid.

| Column Name    | Data Type     | Constraints              | Description                                                                 |
|----------------|---------------|--------------------------|-----------------------------------------------------------------------------|
| `id`           | `SERIAL`      | `PRIMARY KEY`            | Unique identifier for the account.                                          |
| `user_id`      | `INTEGER`     | `REFERENCES users(id)`   | Foreign key linking to the `users` table.                                   |
| `plaid_item_id`| `VARCHAR(255)`| `UNIQUE`, `NOT NULL`     | The `item_id` from Plaid, representing a set of credentials at an institution. |
| `access_token` | `VARCHAR(255)`| `NOT NULL`               | The `access_token` from Plaid, used to fetch data for the item. **Encrypt this field.** |
| `institution_name` | `VARCHAR(255)`|                      | The name of the financial institution (e.g., "Chase Bank").                 |
| `created_at`   | `TIMESTAMPTZ` | `DEFAULT now()`          | Timestamp of when the account was linked.                                   |

---

### Table: `categories`

Stores the spending categories. This can be pre-populated with common categories and users can add their own.

| Column Name  | Data Type     | Constraints          | Description                               |
|--------------|---------------|----------------------|-------------------------------------------|
| `id`         | `SERIAL`      | `PRIMARY KEY`        | Unique identifier for the category.       |
| `user_id`    | `INTEGER`     | `REFERENCES users(id)`| Foreign key for user-defined categories. `NULL` for default categories. |
| `name`       | `VARCHAR(255)`| `NOT NULL`           | The name of the category (e.g., "Groceries", "Transport"). |
| `is_default` | `BOOLEAN`     | `DEFAULT false`      | `true` if this is a system-wide default category. |

**Note:** The combination of `user_id` and `name` should be unique for custom categories.

---

### Table: `transactions`

Stores all the transactions fetched from Plaid.

| Column Name          | Data Type        | Constraints                | Description                                                                 |
|----------------------|------------------|----------------------------|-----------------------------------------------------------------------------|
| `id`                 | `SERIAL`         | `PRIMARY KEY`              | Unique identifier for the transaction record in our database.               |
| `plaid_transaction_id`| `VARCHAR(255)`   | `UNIQUE`, `NOT NULL`       | The unique transaction ID from Plaid. Used to prevent duplicates.           |
| `account_id`         | `INTEGER`        | `REFERENCES accounts(id)`  | Foreign key linking to the account this transaction belongs to.             |
| `category_id`        | `INTEGER`        | `REFERENCES categories(id)`| Foreign key linking to the `categories` table. `NULL` if uncategorized.     |
| `merchant_name`      | `VARCHAR(255)`   |                            | The merchant name provided by Plaid.                                        |
| `description`        | `TEXT`           | `NOT NULL`                 | The transaction description from Plaid.                                     |
| `amount`             | `DECIMAL(10, 2)` | `NOT NULL`                 | The transaction amount. Positive for income, negative for expenses.         |
| `date`               | `DATE`           | `NOT NULL`                 | The date the transaction occurred.                                          |
| `created_at`         | `TIMESTAMPTZ`    | `DEFAULT now()`            | Timestamp of when the transaction was saved to our database.                |

---

### Table: `budgets`

Stores the monthly budget limits set by users for each category.

| Column Name  | Data Type        | Constraints                 | Description                                                              |
|--------------|------------------|-----------------------------|--------------------------------------------------------------------------|
| `id`         | `SERIAL`         | `PRIMARY KEY`               | Unique identifier for the budget entry.                                  |
| `user_id`    | `INTEGER`        | `REFERENCES users(id)`      | Foreign key linking to the user who set the budget.                      |
| `category_id`| `INTEGER`        | `REFERENCES categories(id)` | Foreign key linking to the category for which the budget is set.         |
| `amount`     | `DECIMAL(10, 2)` | `NOT NULL`                  | The monthly budget amount for this category.                             |
| `month`      | `DATE`           | `NOT NULL`                  | The first day of the month for which this budget is active (e.g., '2023-11-01'). |
| `created_at` | `TIMESTAMPTZ`    | `DEFAULT now()`             | Timestamp of when the budget was created or last updated.                |

**Constraint:** A user can only have one budget per category per month. `UNIQUE(user_id, category_id, month)`.

---

### Table: `merchant_category_rules`

A simple table to store rules for auto-categorization. When a user categorizes a transaction, a rule is created here.

| Column Name    | Data Type     | Constraints                 | Description                                                         |
|----------------|---------------|-----------------------------|---------------------------------------------------------------------|
| `id`           | `SERIAL`      | `PRIMARY KEY`               | Unique identifier for the rule.                                     |
| `user_id`      | `INTEGER`     | `REFERENCES users(id)`      | Foreign key linking to the user who owns this rule.                 |
| `merchant_name`| `VARCHAR(255)`| `NOT NULL`                  | The merchant name to match against.                                 |
| `category_id`  | `INTEGER`     | `REFERENCES categories(id)` | The category to assign when a merchant match is found.              |

**Constraint:** The combination of `user_id` and `merchant_name` must be unique. When a user re-categorizes a transaction from the same merchant, this rule should be updated (`ON CONFLICT` clause).