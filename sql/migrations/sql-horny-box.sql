CREATE TABLE nutrient_groups (
    id          SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code        TEXT NOT NULL UNIQUE,
    name        TEXT NOT NULL UNIQUE,
    display_order SMALLINT NOT NULL
);

CREATE TABLE nutrients (
    id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    code        TEXT NOT NULL UNIQUE,
    name        TEXT NOT NULL,

    group_id    SMALLINT NOT NULL
        REFERENCES nutrient_groups(id),

    parent_code TEXT
        REFERENCES nutrients(code),

    unit        TEXT NOT NULL,

    display_order SMALLINT NOT NULL DEFAULT 0,

    is_calculated BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE foods (
    id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    name        TEXT NOT NULL,
    description TEXT,

    -- Reference state of the food:
    -- raw, cooked, dried, roasted, etc.
    preparation TEXT NOT NULL DEFAULT 'raw',

    -- Whether the nutritional composition is based on
    -- the edible portion of the food.
    edible_portion BOOLEAN NOT NULL DEFAULT TRUE,

    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE food_nutrients (
    food_id     UUID NOT NULL
        REFERENCES foods(id) ON DELETE CASCADE,

    nutrient_id INTEGER NOT NULL
        REFERENCES nutrients(id),

    -- Nutrient quantity per 100 g of food.
    amount      NUMERIC(14, 6) NOT NULL
        CHECK (amount >= 0),

    PRIMARY KEY (food_id, nutrient_id),
    SOURCE TEXT
);

CREATE INDEX idx_food_nutrients_nutrient
    ON food_nutrients(nutrient_id);

INSERT INTO nutrient_groups (code, name, display_order)
VALUES
    ('lipids', 'Lipids', 1),
    ('protein', 'Protein', 2),
    ('minerals', 'Minerals', 3),
    ('carbohydrates', 'Carbohydrates', 4),
    ('vitamins', 'Vitamins', 5),
    ('general', 'General', 6);

INSERT INTO nutrients (
    code,
    name,
    group_id,
    parent_code,
    unit,
    display_order,
    is_calculated
)
VALUES

-- =====================================================
-- LIPIDS
-- =====================================================

('fat', 'Fat', 1, NULL, 'g', 1, FALSE),

('monounsaturated', 'Monounsaturated', 1, 'fat', 'g', 2, FALSE),

('polyunsaturated', 'Polyunsaturated', 1, 'fat', 'g', 3, FALSE),

('omega_3', 'Omega-3', 1, 'polyunsaturated', 'g', 4, FALSE),

('ala', 'ALA', 1, 'omega_3', 'g', 5, FALSE),
('dha', 'DHA', 1, 'omega_3', 'g', 6, FALSE),
('epa', 'EPA', 1, 'omega_3', 'g', 7, FALSE),

('omega_6', 'Omega-6', 1, 'polyunsaturated', 'g', 8, FALSE),

('aa', 'AA', 1, 'omega_6', 'g', 9, FALSE),
('la', 'LA', 1, 'omega_6', 'g', 10, FALSE),

('saturated', 'Saturated', 1, 'fat', 'g', 11, FALSE),
('trans_fats', 'Trans-Fats', 1, 'fat', 'g', 12, FALSE),

('cholesterol', 'Cholesterol', 1, NULL, 'mg', 13, FALSE),
('phytosterol', 'Phytosterol', 1, NULL, 'mg', 14, FALSE),

-- =====================================================
-- PROTEIN
-- =====================================================

('protein', 'Protein', 2, NULL, 'g', 1, FALSE),

('histidine', 'Histidine', 2, 'protein', 'g', 2, FALSE),
('isoleucine', 'Isoleucine', 2, 'protein', 'g', 3, FALSE),
('leucine', 'Leucine', 2, 'protein', 'g', 4, FALSE),
('lysine', 'Lysine', 2, 'protein', 'g', 5, FALSE),
('methionine', 'Methionine', 2, 'protein', 'g', 6, FALSE),
('phenylalanine', 'Phenylalanine', 2, 'protein', 'g', 7, FALSE),
('threonine', 'Threonine', 2, 'protein', 'g', 8, FALSE),
('tryptophan', 'Tryptophan', 2, 'protein', 'g', 9, FALSE),
('tyrosine', 'Tyrosine', 2, 'protein', 'g', 10, FALSE),
('valine', 'Valine', 2, 'protein', 'g', 11, FALSE),

-- =====================================================
-- MINERALS
-- =====================================================

('calcium', 'Calcium', 3, NULL, 'mg', 1, FALSE),
('copper', 'Copper', 3, NULL, 'mg', 2, FALSE),
('iron', 'Iron', 3, NULL, 'mg', 3, FALSE),
('magnesium', 'Magnesium', 3, NULL, 'mg', 4, FALSE),
('manganese', 'Manganese', 3, NULL, 'mg', 5, FALSE),
('phosphorus', 'Phosphorus', 3, NULL, 'mg', 6, FALSE),
('potassium', 'Potassium', 3, NULL, 'mg', 7, FALSE),
('selenium', 'Selenium', 3, NULL, 'µg', 8, FALSE),
('sodium', 'Sodium', 3, NULL, 'mg', 9, FALSE),
('zinc', 'Zinc', 3, NULL, 'mg', 10, FALSE),

-- =====================================================
-- CARBOHYDRATES
-- =====================================================

('carbohydrates', 'Carbs', 4, NULL, 'g', 1, FALSE),

('net_carbs', 'Net Carbs', 4, 'carbohydrates', 'g', 2, TRUE),

('fiber', 'Fiber', 4, 'carbohydrates', 'g', 3, FALSE),

('insoluble_fiber', 'Insoluble Fiber', 4, 'fiber', 'g', 4, FALSE),
('soluble_fiber', 'Soluble Fiber', 4, 'fiber', 'g', 5, FALSE),

('starch', 'Starch', 4, 'carbohydrates', 'g', 6, FALSE),

('sugars', 'Sugars', 4, 'carbohydrates', 'g', 7, FALSE),

('allulose', 'Allulose', 4, 'sugars', 'g', 8, FALSE),
('fructose', 'Fructose', 4, 'sugars', 'g', 9, FALSE),
('galactose', 'Galactose', 4, 'sugars', 'g', 10, FALSE),
('glucose', 'Glucose', 4, 'sugars', 'g', 11, FALSE),
('lactose', 'Lactose', 4, 'sugars', 'g', 12, FALSE),
('sucrose', 'Sucrose', 4, 'sugars', 'g', 13, FALSE),

('added_sugars', 'Added Sugars', 4, 'carbohydrates', 'g', 14, FALSE),
('sugar_alcohol', 'Sugar Alcohol', 4, 'carbohydrates', 'g', 15, FALSE),

-- =====================================================
-- VITAMINS
-- =====================================================

('vitamin_b1', 'B1 (Thiamine)', 5, NULL, 'mg', 1, FALSE),
('vitamin_b2', 'B2 (Riboflavin)', 5, NULL, 'mg', 2, FALSE),
('vitamin_b3', 'B3 (Niacin)', 5, NULL, 'mg', 3, FALSE),
('vitamin_b5', 'B5 (Pantothenic Acid)', 5, NULL, 'mg', 4, FALSE),
('vitamin_b6', 'B6 (Pyridoxine)', 5, NULL, 'mg', 5, FALSE),
('vitamin_b12', 'B12 (Cobalamin)', 5, NULL, 'µg', 6, FALSE),
('choline', 'Choline', 5, NULL, 'mg', 7, FALSE),
('folate', 'Folate', 5, NULL, 'µg', 8, FALSE),
('retinol', 'Retinol', 5, NULL, 'µg', 9, FALSE),
('vitamin_c', 'Vitamin C', 5, NULL, 'mg', 10, FALSE),
('vitamin_d', 'Vitamin D', 5, NULL, 'µg', 11, FALSE),

-- =====================================================
-- GENERAL
-- =====================================================

('energy', 'Energy', 6, NULL, 'kcal', 1, FALSE),
('caffeine', 'Caffeine', 6, NULL, 'mg', 2, FALSE),
('oxalate', 'Oxalate', 6, NULL, 'mg', 3, FALSE),
('phytate', 'Phytate', 6, NULL, 'mg', 4, FALSE),
('water', 'Water', 6, NULL, 'g', 5, FALSE);

-- Possible sources:
-- Your own measurements or research.
-- USDA FoodData Central.
-- Canadian Nutrient File.
-- A manufacturer.
-- Another nutritional database.
