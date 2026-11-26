-- =====================================================
-- 智查查 2026-11-25 至 2026-11-26 数据库部署脚本
-- 数据库：zhichacha
-- 内容：
--   1. 新增店铺快递补发拒收台账表 express_ledger
--   2. 台账表补充 express_company / resend_company / urgency
--   3. 订单表 order 补充 order_status
-- 说明：可重复执行；已经存在的表或字段会自动跳过，不删除、不清空任何数据
-- =====================================================

USE `zhichacha`;

-- 1. 店铺快递补发拒收台账表（首次部署直接包含全部最新字段）
CREATE TABLE IF NOT EXISTS `express_ledger` (
  `id`              INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`         INT NOT NULL COMMENT '所属用户ID（账号隔离）',
  `shop_id`         VARCHAR(64) NOT NULL DEFAULT '' COMMENT '店铺ID',
  `shop_name`       VARCHAR(128) NOT NULL DEFAULT '' COMMENT '店铺名称',
  `order_no`        VARCHAR(64) NOT NULL COMMENT '京东订单号（必填，创建后不可修改）',
  `goods_name`      VARCHAR(255) NOT NULL DEFAULT '' COMMENT '商品名称',
  `buy_order_no`    VARCHAR(64) NOT NULL DEFAULT '' COMMENT '采购订单号（京巴士关联单）',
  `express_no`      VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递单号',
  `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递公司（对应 express_no）',
  `resend_no`       VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递单号（补发件的快递单号）',
  `resend_company`  VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）',
  `type`            VARCHAR(16) NOT NULL DEFAULT '拒收' COMMENT '类型: 拒收/补发/售后/其它（必填）',
  `status`          VARCHAR(16) NOT NULL DEFAULT '待处理' COMMENT '状态: 待处理/已处理/已完结（必填）',
  `urgency`         VARCHAR(8) NOT NULL DEFAULT '低' COMMENT '紧急程度: 低/中/高（默认低）',
  `notified`        VARCHAR(16) NOT NULL DEFAULT '未通知' COMMENT '是否已通知: 未通知/短信/客服/短信+客服',
  `remark`          VARCHAR(200) NOT NULL DEFAULT '' COMMENT '备注（200字内）',
  `created_at`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '日期（创建时间）',
  `updated_at`      DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_user_status` (`user_id`, `status`),
  KEY `idx_order_no` (`order_no`),
  KEY `idx_shop` (`shop_id`),
  KEY `idx_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='店铺快递补发拒收台账';

-- 2. 已提前建过 express_ledger 时，只补充缺失字段，避免 CREATE IF NOT EXISTS 不补列的问题
SET @ddl = (
  SELECT IF(
    COUNT(*) = 0,
    "ALTER TABLE `express_ledger` ADD COLUMN `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递公司（对应 express_no）' AFTER `express_no`",
    "SELECT 'express_ledger.express_company 已存在，跳过' AS message"
  )
  FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'express_ledger'
    AND COLUMN_NAME = 'express_company'
);
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl = (
  SELECT IF(
    COUNT(*) = 0,
    "ALTER TABLE `express_ledger` ADD COLUMN `resend_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）' AFTER `resend_no`",
    "SELECT 'express_ledger.resend_company 已存在，跳过' AS message"
  )
  FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'express_ledger'
    AND COLUMN_NAME = 'resend_company'
);
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

SET @ddl = (
  SELECT IF(
    COUNT(*) = 0,
    "ALTER TABLE `express_ledger` ADD COLUMN `urgency` VARCHAR(8) NOT NULL DEFAULT '低' COMMENT '紧急程度: 低/中/高（默认低）' AFTER `status`",
    "SELECT 'express_ledger.urgency 已存在，跳过' AS message"
  )
  FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'express_ledger'
    AND COLUMN_NAME = 'urgency'
);
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 3. 订单表新增订单状态原文，供插件同步及已取消订单覆盖逻辑使用
SET @ddl = (
  SELECT IF(
    COUNT(*) = 0,
    "ALTER TABLE `order` ADD COLUMN `order_status` VARCHAR(50) DEFAULT '' COMMENT '订单状态原文：如 待出库/已出库/已完成/已取消' AFTER `order_time`",
    "SELECT 'order.order_status 已存在，跳过' AS message"
  )
  FROM information_schema.COLUMNS
  WHERE TABLE_SCHEMA = DATABASE()
    AND TABLE_NAME = 'order'
    AND COLUMN_NAME = 'order_status'
);
PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- 4. 部署后核验：正常应返回 4 个字段
SELECT
  TABLE_NAME,
  COLUMN_NAME,
  COLUMN_TYPE,
  IS_NULLABLE,
  COLUMN_DEFAULT
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND (
    (TABLE_NAME = 'order' AND COLUMN_NAME = 'order_status')
    OR
    (TABLE_NAME = 'express_ledger' AND COLUMN_NAME IN ('express_company', 'resend_company', 'urgency'))
  )
ORDER BY TABLE_NAME, COLUMN_NAME;
