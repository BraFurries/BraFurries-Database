-- Unknown supplier is not a synthetic supplier. Keep existing FK and costs.
ALTER TABLE commerce_production_batches
    MODIFY COLUMN supplier_id BIGINT UNSIGNED NULL;
