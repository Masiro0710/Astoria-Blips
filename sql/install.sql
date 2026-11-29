CREATE TABLE IF NOT EXISTS `astoria_shop_settings` (
    `shop_job` VARCHAR(64) NOT NULL,
    `birdy_username` VARCHAR(64) DEFAULT NULL,
    `open_message` TEXT DEFAULT NULL,
    `close_message` TEXT DEFAULT NULL,
    PRIMARY KEY (`shop_job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `astoria_shop_menu_location` (
    `id` TINYINT UNSIGNED NOT NULL,
    `x` DOUBLE NOT NULL,
    `y` DOUBLE NOT NULL,
    `z` DOUBLE NOT NULL,
    PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
