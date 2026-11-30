-- PABILI POS - Initial Supabase Schema
-- This migration creates all tables matching the Drift local database

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================================
-- USERS & AUTHENTICATION
-- ============================================================================

CREATE TABLE users (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    email VARCHAR(255) NOT NULL UNIQUE,
    name VARCHAR(255) NOT NULL,
    role VARCHAR(50) NOT NULL DEFAULT 'cashier', -- admin, manager, cashier
    pin_hash VARCHAR(255),
    phone VARCHAR(50),
    avatar_url TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true,
    last_login_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced' -- synced, pending, conflict
);

CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_users_is_active ON users(is_active);
CREATE INDEX idx_users_uuid ON users(uuid);

-- ============================================================================
-- REGISTERS & SHIFTS
-- ============================================================================

CREATE TABLE registers (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    name VARCHAR(255) NOT NULL,
    location VARCHAR(255),
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE TABLE shifts (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    register_id BIGINT NOT NULL REFERENCES registers(id),
    user_id BIGINT NOT NULL REFERENCES users(id),
    status VARCHAR(50) NOT NULL DEFAULT 'open', -- open, closed
    start_time TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    end_time TIMESTAMPTZ,
    opening_cash DECIMAL(12,2) NOT NULL DEFAULT 0,
    closing_cash DECIMAL(12,2),
    expected_cash DECIMAL(12,2),
    cash_count DECIMAL(12,2),
    card_count DECIMAL(12,2),
    digital_count DECIMAL(12,2),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_shifts_register_id ON shifts(register_id);
CREATE INDEX idx_shifts_user_id ON shifts(user_id);
CREATE INDEX idx_shifts_status ON shifts(status);
CREATE INDEX idx_shifts_start_time ON shifts(start_time);
CREATE INDEX idx_shifts_uuid ON shifts(uuid);

-- ============================================================================
-- CATEGORIES & PRODUCTS
-- ============================================================================

CREATE TABLE categories (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    image_url TEXT,
    parent_id BIGINT REFERENCES categories(id),
    sort_order INTEGER NOT NULL DEFAULT 0,
    color VARCHAR(7),
    icon VARCHAR(100),
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_categories_parent_id ON categories(parent_id);
CREATE INDEX idx_categories_is_active ON categories(is_active);
CREATE INDEX idx_categories_uuid ON categories(uuid);

CREATE TABLE products (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    category_id BIGINT REFERENCES categories(id),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    sku VARCHAR(100) UNIQUE,
    barcode VARCHAR(100) UNIQUE,
    image_url TEXT,
    cost_price DECIMAL(12,2) NOT NULL DEFAULT 0,
    price DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax_rate DECIMAL(5,4) NOT NULL DEFAULT 0.1200,
    unit VARCHAR(50) NOT NULL DEFAULT 'pcs',
    stock_quantity INTEGER NOT NULL DEFAULT 0,
    low_stock_threshold INTEGER NOT NULL DEFAULT 10,
    track_stock BOOLEAN NOT NULL DEFAULT true,
    allow_decimal_quantity BOOLEAN NOT NULL DEFAULT false,
    is_active BOOLEAN NOT NULL DEFAULT true,
    is_favorite BOOLEAN NOT NULL DEFAULT false,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_products_category_id ON products(category_id);
CREATE INDEX idx_products_sku ON products(sku);
CREATE INDEX idx_products_barcode ON products(barcode);
CREATE INDEX idx_products_is_active ON products(is_active);
CREATE INDEX idx_products_is_favorite ON products(is_favorite);
CREATE INDEX idx_products_uuid ON products(uuid);

CREATE TABLE product_variants (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    product_id BIGINT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    sku VARCHAR(100) UNIQUE,
    barcode VARCHAR(100) UNIQUE,
    price_adjustment DECIMAL(12,2) NOT NULL DEFAULT 0,
    stock_quantity INTEGER NOT NULL DEFAULT 0,
    low_stock_threshold INTEGER NOT NULL DEFAULT 5,
    is_active BOOLEAN NOT NULL DEFAULT true,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_product_variants_product_id ON product_variants(product_id);
CREATE INDEX idx_product_variants_sku ON product_variants(sku);
CREATE INDEX idx_product_variants_barcode ON product_variants(barcode);
CREATE INDEX idx_product_variants_uuid ON product_variants(uuid);

-- ============================================================================
-- CUSTOMERS
-- ============================================================================

CREATE TABLE customers (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    code VARCHAR(50) UNIQUE,
    name VARCHAR(255) NOT NULL,
    phone VARCHAR(50),
    email VARCHAR(255),
    address TEXT,
    birthday DATE,
    tier VARCHAR(50) NOT NULL DEFAULT 'regular', -- regular, silver, gold, platinum
    loyalty_points INTEGER NOT NULL DEFAULT 0,
    store_credit DECIMAL(12,2) NOT NULL DEFAULT 0,
    credit_limit DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax_exempt BOOLEAN NOT NULL DEFAULT false,
    tax_id VARCHAR(100),
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_customers_code ON customers(code);
CREATE INDEX idx_customers_phone ON customers(phone);
CREATE INDEX idx_customers_email ON customers(email);
CREATE INDEX idx_customers_tier ON customers(tier);
CREATE INDEX idx_customers_is_active ON customers(is_active);
CREATE INDEX idx_customers_uuid ON customers(uuid);

CREATE TABLE customer_transactions (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    customer_id BIGINT NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL, -- sale, payment, loyalty_earned, loyalty_redeemed, credit_added, credit_used, adjustment
    amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    points INTEGER NOT NULL DEFAULT 0,
    reference_id BIGINT,
    reference_type VARCHAR(50),
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_customer_transactions_customer_id ON customer_transactions(customer_id);
CREATE INDEX idx_customer_transactions_type ON customer_transactions(type);
CREATE INDEX idx_customer_transactions_created_at ON customer_transactions(created_at);
CREATE INDEX idx_customer_transactions_uuid ON customer_transactions(uuid);

-- ============================================================================
-- ORDERS & PAYMENTS
-- ============================================================================

CREATE TABLE orders (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    order_number VARCHAR(50) NOT NULL UNIQUE,
    user_id BIGINT REFERENCES users(id),
    customer_id BIGINT REFERENCES customers(id),
    register_id BIGINT REFERENCES registers(id),
    shift_id BIGINT REFERENCES shifts(id),
    status VARCHAR(50) NOT NULL DEFAULT 'pending', -- pending, completed, cancelled, refunded, on_hold
    subtotal DECIMAL(12,2) NOT NULL DEFAULT 0,
    discount_total DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax_total DECIMAL(12,2) NOT NULL DEFAULT 0,
    total DECIMAL(12,2) NOT NULL DEFAULT 0,
    paid_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    change_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    notes TEXT,
    completed_at TIMESTAMPTZ,
    synced_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_orders_order_number ON orders(order_number);
CREATE INDEX idx_orders_user_id ON orders(user_id);
CREATE INDEX idx_orders_customer_id ON orders(customer_id);
CREATE INDEX idx_orders_register_id ON orders(register_id);
CREATE INDEX idx_orders_shift_id ON orders(shift_id);
CREATE INDEX idx_orders_status ON orders(status);
CREATE INDEX idx_orders_created_at ON orders(created_at);
CREATE INDEX idx_orders_uuid ON orders(uuid);

CREATE TABLE order_items (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id BIGINT NOT NULL REFERENCES products(id),
    variant_id BIGINT REFERENCES product_variants(id),
    quantity INTEGER NOT NULL DEFAULT 1,
    unit_price DECIMAL(12,2) NOT NULL DEFAULT 0,
    discount DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax_rate DECIMAL(5,4) NOT NULL DEFAULT 0.1200,
    total DECIMAL(12,2) NOT NULL DEFAULT 0,
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_order_items_order_id ON order_items(order_id);
CREATE INDEX idx_order_items_product_id ON order_items(product_id);
CREATE INDEX idx_order_items_variant_id ON order_items(variant_id);
CREATE INDEX idx_order_items_uuid ON order_items(uuid);

CREATE TABLE payments (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    method VARCHAR(50) NOT NULL, -- cash, card, gcash, maya, credit, split
    amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    reference VARCHAR(255),
    status VARCHAR(50) NOT NULL DEFAULT 'completed', -- pending, completed, failed, refunded
    terminal_data JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_payments_order_id ON payments(order_id);
CREATE INDEX idx_payments_method ON payments(method);
CREATE INDEX idx_payments_uuid ON payments(uuid);

-- ============================================================================
-- INVENTORY
-- ============================================================================

CREATE TABLE stock_movements (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    product_id BIGINT NOT NULL REFERENCES products(id),
    variant_id BIGINT REFERENCES product_variants(id),
    type VARCHAR(50) NOT NULL, -- sale, return, adjustment_in, adjustment_out, transfer_in, transfer_out, purchase, waste
    quantity_change INTEGER NOT NULL,
    quantity_before INTEGER NOT NULL,
    quantity_after INTEGER NOT NULL,
    reason TEXT,
    reference_id BIGINT,
    reference_type VARCHAR(50),
    user_id BIGINT REFERENCES users(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_stock_movements_product_id ON stock_movements(product_id);
CREATE INDEX idx_stock_movements_variant_id ON stock_movements(variant_id);
CREATE INDEX idx_stock_movements_type ON stock_movements(type);
CREATE INDEX idx_stock_movements_created_at ON stock_movements(created_at);
CREATE INDEX idx_stock_movements_uuid ON stock_movements(uuid);

CREATE TABLE stock_adjustments (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    product_id BIGINT NOT NULL REFERENCES products(id),
    variant_id BIGINT REFERENCES product_variants(id),
    adjustment_type VARCHAR(50) NOT NULL, -- increase, decrease, set
    quantity_change INTEGER NOT NULL,
    quantity_before INTEGER NOT NULL,
    quantity_after INTEGER NOT NULL,
    reason TEXT NOT NULL,
    user_id BIGINT NOT NULL REFERENCES users(id),
    approved_by BIGINT REFERENCES users(id),
    approved_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    version INTEGER NOT NULL DEFAULT 1,
    sync_status VARCHAR(20) NOT NULL DEFAULT 'synced'
);

CREATE INDEX idx_stock_adjustments_product_id ON stock_adjustments(product_id);
CREATE INDEX idx_stock_adjustments_variant_id ON stock_adjustments(variant_id);
CREATE INDEX idx_stock_adjustments_user_id ON stock_adjustments(user_id);
CREATE INDEX idx_stock_adjustments_created_at ON stock_adjustments(created_at);
CREATE INDEX idx_stock_adjustments_uuid ON stock_adjustments(uuid);

-- ============================================================================
-- SETTINGS
-- ============================================================================

CREATE TABLE settings (
    id BIGSERIAL PRIMARY KEY,
    key VARCHAR(255) NOT NULL UNIQUE,
    value TEXT,
    description TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ============================================================================
-- SYNC QUEUE
-- ============================================================================

CREATE TABLE sync_queue (
    id BIGSERIAL PRIMARY KEY,
    uuid UUID NOT NULL DEFAULT uuid_generate_v4() UNIQUE,
    table_name VARCHAR(100) NOT NULL,
    operation VARCHAR(20) NOT NULL, -- insert, update, delete, upsert
    record_id VARCHAR(255) NOT NULL,
    payload JSONB NOT NULL,
    retry_count INTEGER NOT NULL DEFAULT 0,
    max_retries INTEGER NOT NULL DEFAULT 5,
    status VARCHAR(20) NOT NULL DEFAULT 'pending', -- pending, processing, completed, failed
    error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    processed_at TIMESTAMPTZ
);

CREATE INDEX idx_sync_queue_status ON sync_queue(status);
CREATE INDEX idx_sync_queue_table_name ON sync_queue(table_name);
CREATE INDEX idx_sync_queue_created_at ON sync_queue(created_at);
CREATE INDEX idx_sync_queue_uuid ON sync_queue(uuid);

-- ============================================================================
-- RLS POLICIES (Row Level Security)
-- ============================================================================

-- Enable RLS on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE registers ENABLE ROW LEVEL SECURITY;
ALTER TABLE shifts ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_variants ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE customer_transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_movements ENABLE ROW LEVEL SECURITY;
ALTER TABLE stock_adjustments ENABLE ROW LEVEL SECURITY;
ALTER TABLE settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_queue ENABLE ROW LEVEL SECURITY;

-- Policies: Users can read all, admins can write
CREATE POLICY "Users can read all users" ON users FOR SELECT USING (true);
CREATE POLICY "Admins can manage users" ON users FOR ALL USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND role = 'admin')
);

-- Similar policies for other tables (adjust based on your auth strategy)
-- For simplicity, allowing all authenticated users to read/write their own data

-- ============================================================================
-- FUNCTIONS & TRIGGERS
-- ============================================================================

-- Updated at trigger
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_registers_updated_at BEFORE UPDATE ON registers FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_shifts_updated_at BEFORE UPDATE ON shifts FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_categories_updated_at BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_products_updated_at BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_product_variants_updated_at BEFORE UPDATE ON product_variants FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_customers_updated_at BEFORE UPDATE ON customers FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_orders_updated_at BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_order_items_updated_at BEFORE UPDATE ON order_items FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_payments_updated_at BEFORE UPDATE ON payments FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_stock_movements_updated_at BEFORE UPDATE ON stock_movements FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_stock_adjustments_updated_at BEFORE UPDATE ON stock_adjustments FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_settings_updated_at BEFORE UPDATE ON settings FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();
CREATE TRIGGER update_sync_queue_updated_at BEFORE UPDATE ON sync_queue FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Function to create order with items and payments atomically
CREATE OR REPLACE FUNCTION create_order(
    order_data JSONB,
    items JSONB,
    payments JSONB
) RETURNS JSONB AS $$
DECLARE
    new_order_id BIGINT;
    new_order_uuid UUID;
    item_record JSONB;
    payment_record JSONB;
BEGIN
    -- Insert order
    INSERT INTO orders (
        uuid, order_number, user_id, customer_id, register_id, shift_id,
        status, subtotal, discount_total, tax_total, total, paid_amount, change_amount,
        notes, completed_at, created_at, updated_at
    ) VALUES (
        uuid_generate_v4(),
        order_data->>'order_number',
        (order_data->>'user_id')::BIGINT,
        (order_data->>'customer_id')::BIGINT,
        (order_data->>'register_id')::BIGINT,
        (order_data->>'shift_id')::BIGINT,
        order_data->>'status',
        (order_data->>'subtotal')::DECIMAL,
        (order_data->>'discount_total')::DECIMAL,
        (order_data->>'tax_total')::DECIMAL,
        (order_data->>'total')::DECIMAL,
        (order_data->>'paid_amount')::DECIMAL,
        (order_data->>'change_amount')::DECIMAL,
        order_data->>'notes',
        CASE WHEN (order_data->>'completed_at') IS NOT NULL THEN (order_data->>'completed_at')::TIMESTAMPTZ ELSE NULL END,
        NOW(),
        NOW()
    ) RETURNING id, uuid INTO new_order_id, new_order_uuid;

    -- Insert order items
    FOR item_record IN SELECT * FROM jsonb_array_elements(items)
    LOOP
        INSERT INTO order_items (
            uuid, order_id, product_id, variant_id, quantity, unit_price,
            discount, tax_rate, total, notes, created_at
        ) VALUES (
            uuid_generate_v4(),
            new_order_id,
            (item_record->>'product_id')::BIGINT,
            CASE WHEN (item_record->>'variant_id') IS NOT NULL THEN (item_record->>'variant_id')::BIGINT ELSE NULL END,
            (item_record->>'quantity')::INTEGER,
            (item_record->>'unit_price')::DECIMAL,
            (item_record->>'discount')::DECIMAL,
            (item_record->>'tax_rate')::DECIMAL,
            (item_record->>'total')::DECIMAL,
            item_record->>'notes',
            NOW()
        );

        -- Update product stock
        IF (item_record->>'variant_id') IS NOT NULL THEN
            UPDATE product_variants SET
                stock_quantity = stock_quantity - (item_record->>'quantity')::INTEGER,
                updated_at = NOW(),
                version = version + 1
            WHERE id = (item_record->>'variant_id')::BIGINT;
        ELSE
            UPDATE products SET
                stock_quantity = stock_quantity - (item_record->>'quantity')::INTEGER,
                updated_at = NOW(),
                version = version + 1
            WHERE id = (item_record->>'product_id')::BIGINT;
        END IF;
    END LOOP;

    -- Insert payments
    FOR payment_record IN SELECT * FROM jsonb_array_elements(payments)
    LOOP
        INSERT INTO payments (
            uuid, order_id, method, amount, reference, status, terminal_data, created_at
        ) VALUES (
            uuid_generate_v4(),
            new_order_id,
            payment_record->>'method',
            (payment_record->>'amount')::DECIMAL,
            payment_record->>'reference',
            payment_record->>'status',
            payment_record->>'terminal_data',
            NOW()
        );
    END LOOP;

    RETURN jsonb_build_object('id', new_order_id, 'uuid', new_order_uuid);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Function to adjust stock
CREATE OR REPLACE FUNCTION adjust_stock(
    p_product_id BIGINT,
    p_quantity INTEGER,
    p_variant_id BIGINT DEFAULT NULL
) RETURNS VOID AS $$
DECLARE
    v_current_stock INTEGER;
BEGIN
    IF p_variant_id IS NOT NULL THEN
        SELECT stock_quantity INTO v_current_stock FROM product_variants WHERE id = p_variant_id;
        UPDATE product_variants SET
            stock_quantity = stock_quantity + p_quantity,
            updated_at = NOW(),
            version = version + 1
        WHERE id = p_variant_id;
    ELSE
        SELECT stock_quantity INTO v_current_stock FROM products WHERE id = p_product_id;
        UPDATE products SET
            stock_quantity = stock_quantity + p_quantity,
            updated_at = NOW(),
            version = version + 1
        WHERE id = p_product_id;
    END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ============================================================================
-- DEFAULT DATA
-- ============================================================================

-- Insert default settings
INSERT INTO settings (key, value, description) VALUES
('dark_mode', 'false', 'Enable dark mode'),
('sound_enabled', 'true', 'Enable sound effects'),
('haptic_enabled', 'true', 'Enable haptic feedback'),
('language', 'en', 'App language'),
('currency', 'PHP', 'Currency code'),
('auto_print_receipt', 'false', 'Auto print receipt after sale'),
('show_tax_on_receipt', 'true', 'Show tax on receipt'),
('show_discount_on_receipt', 'true', 'Show discount on receipt'),
('receipt_width', '58', 'Receipt paper width in mm'),
('default_tax_rate', '0.12', 'Default tax rate (12%)'),
('business_name', 'PABILI', 'Business name'),
('business_address', '', 'Business address'),
('business_phone', '', 'Business phone'),
('business_email', '', 'Business email'),
('business_tin', '', 'Business TIN'),
('printer_connection_type', 'bluetooth', 'Printer connection type'),
('printer_paper_width', '58', 'Printer paper width in mm'),
('printer_auto_cut', 'true', 'Auto cut paper after print'),
('scanner_type', 'camera', 'Scanner type'),
('scanner_beep_enabled', 'true', 'Scanner beep sound'),
('scanner_vibration_enabled', 'true', 'Scanner vibration feedback'),
('sync_auto', 'true', 'Auto sync enabled'),
('sync_interval_minutes', '15', 'Sync interval in minutes'),
('sync_wifi_only', 'false', 'Sync only on WiFi'),
('sync_charging_only', 'false', 'Sync only when charging')
ON CONFLICT (key) DO NOTHING;

-- Insert default categories
INSERT INTO categories (uuid, name, description, sort_order, color, icon, is_active) VALUES
('11111111-1111-1111-1111-111111111111', 'Food', 'Food items', 1, '#EF4444', 'restaurant', true),
('22222222-2222-2222-2222-222222222222', 'Beverages', 'Drinks and beverages', 2, '#3B82F6', 'local_drink', true),
('33333333-3333-3333-3333-333333333333', 'Snacks', 'Snack items', 3, '#F59E0B', 'cookie', true),
('44444444-4444-4444-4444-444444444444', 'Household', 'Household essentials', 4, '#8B5CF6', 'home', true),
('55555555-5555-5555-5555-555555555555', 'Personal Care', 'Personal care products', 5, '#EC4899', 'face', true)
ON CONFLICT (uuid) DO NOTHING;

-- Insert default register
INSERT INTO registers (uuid, name, location, is_active) VALUES
('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Main Register', 'Front Counter', true)
ON CONFLICT (uuid) DO NOTHING;