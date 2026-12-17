CREATE TABLE customer (
                          id BIGINT GENERATED ALWAYS AS IDENTITY,
                          first_name VARCHAR(100) NOT NULL,
                          last_name VARCHAR(100) NOT NULL,
                          email VARCHAR(255) NOT NULL,
                          status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
                          created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
                          updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

                          CONSTRAINT pk_customer
                              PRIMARY KEY (id),

                          CONSTRAINT uq_customer_email
                              UNIQUE (email),

                          CONSTRAINT chk_customer_status
                              CHECK (status IN ('ACTIVE', 'INACTIVE'))
);

CREATE TABLE account (
                         id BIGINT GENERATED ALWAYS AS IDENTITY,
                         customer_id BIGINT NOT NULL,
                         account_number VARCHAR(50) NOT NULL,
                         account_type VARCHAR(20) NOT NULL,
                         balance NUMERIC(19, 2) NOT NULL DEFAULT 0.00,
                         currency VARCHAR(3) NOT NULL DEFAULT 'NZD',
                         status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
                         version BIGINT NOT NULL DEFAULT 0,
                         created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
                         updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

                         CONSTRAINT pk_account
                             PRIMARY KEY (id),

                         CONSTRAINT uq_account_number
                             UNIQUE (account_number),

                         CONSTRAINT fk_account_customer
                             FOREIGN KEY (customer_id)
                                 REFERENCES customer (id)
                                 ON DELETE RESTRICT,

                         CONSTRAINT chk_account_balance
                             CHECK (balance >= 0 AND balance <> 'NaN'::NUMERIC),

    CONSTRAINT chk_account_type
        CHECK (account_type IN ('CURRENT', 'SAVINGS')),

    CONSTRAINT chk_account_status
        CHECK (status IN ('ACTIVE', 'FROZEN', 'CLOSED')),

    CONSTRAINT chk_account_currency
        CHECK (currency ~ '^[A-Z]{3}$'),

    CONSTRAINT chk_account_version
        CHECK (version >= 0)
);

CREATE INDEX idx_account_customer_id
    ON account (customer_id);

CREATE TABLE transfer_record (
                                 id BIGINT GENERATED ALWAYS AS IDENTITY,
                                 request_id UUID NOT NULL,
                                 from_account_id BIGINT NOT NULL,
                                 to_account_id BIGINT NOT NULL,
                                 amount NUMERIC(19, 2) NOT NULL,
                                 currency VARCHAR(3) NOT NULL,
                                 status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
                                 description VARCHAR(255),
                                 created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
                                 completed_at TIMESTAMPTZ,

                                 CONSTRAINT pk_transfer_record
                                     PRIMARY KEY (id),

                                 CONSTRAINT uq_transfer_request_id
                                     UNIQUE (request_id),

                                 CONSTRAINT fk_transfer_from_account
                                     FOREIGN KEY (from_account_id)
                                         REFERENCES account (id)
                                         ON DELETE RESTRICT,

                                 CONSTRAINT fk_transfer_to_account
                                     FOREIGN KEY (to_account_id)
                                         REFERENCES account (id)
                                         ON DELETE RESTRICT,

                                 CONSTRAINT chk_transfer_amount
                                     CHECK (amount > 0 AND amount <> 'NaN'::NUMERIC),

    CONSTRAINT chk_transfer_different_accounts
        CHECK (from_account_id <> to_account_id),

    CONSTRAINT chk_transfer_currency
        CHECK (currency ~ '^[A-Z]{3}$'),

    CONSTRAINT chk_transfer_status
        CHECK (status IN ('PENDING', 'COMPLETED')),

    CONSTRAINT chk_transfer_completion
        CHECK (
            (status = 'PENDING' AND completed_at IS NULL)
            OR
            (status = 'COMPLETED' AND completed_at IS NOT NULL)
        )
);

CREATE INDEX idx_transfer_from_account
    ON transfer_record (from_account_id, created_at);

CREATE INDEX idx_transfer_to_account
    ON transfer_record (to_account_id, created_at);

CREATE TABLE account_transaction (
                                     id BIGINT GENERATED ALWAYS AS IDENTITY,
                                     account_id BIGINT NOT NULL,
                                     transfer_id BIGINT NOT NULL,
                                     transaction_type VARCHAR(10) NOT NULL,
                                     amount NUMERIC(19, 2) NOT NULL,
                                     balance_before NUMERIC(19, 2) NOT NULL,
                                     balance_after NUMERIC(19, 2) NOT NULL,
                                     created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

                                     CONSTRAINT pk_account_transaction
                                         PRIMARY KEY (id),

                                     CONSTRAINT fk_transaction_account
                                         FOREIGN KEY (account_id)
                                             REFERENCES account (id)
                                             ON DELETE RESTRICT,

                                     CONSTRAINT fk_transaction_transfer
                                         FOREIGN KEY (transfer_id)
                                             REFERENCES transfer_record (id)
                                             ON DELETE RESTRICT,

                                     CONSTRAINT uq_transaction_transfer_type
                                         UNIQUE (transfer_id, transaction_type),

                                     CONSTRAINT chk_transaction_type
                                         CHECK (transaction_type IN ('DEBIT', 'CREDIT')),

                                     CONSTRAINT chk_transaction_amount
                                         CHECK (amount > 0 AND amount <> 'NaN'::NUMERIC),

    CONSTRAINT chk_transaction_balance
        CHECK (
            balance_before >= 0
            AND balance_after >= 0
            AND balance_before <> 'NaN'::NUMERIC
            AND balance_after <> 'NaN'::NUMERIC
        ),

    CONSTRAINT chk_transaction_balance_change
        CHECK (
            (
                transaction_type = 'DEBIT'
                AND balance_after = balance_before - amount
            )
            OR
            (
                transaction_type = 'CREDIT'
                AND balance_after = balance_before + amount
            )
        )
);

CREATE INDEX idx_transaction_account_created
    ON account_transaction (account_id, created_at);