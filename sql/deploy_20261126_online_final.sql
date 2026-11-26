-- =====================================================
-- 智查查线上数据库部署（最终整理版）
-- 日期：2026-11-26
-- 数据库：zhichacha
-- 适用：保留线上现有数据，只新增台账表并补充订单状态字段
-- 执行：MySQL Workbench 打开本文件，整份执行；支持重复执行
-- 安全：不包含 DROP TABLE、TRUNCATE、DELETE，不重建任何已有业务表
-- =====================================================

USE `zhichacha`;

-- ============================================
-- 1. 店铺快递补发拒收台账表
-- 已合并字段：发货快递公司、补发快递公司、紧急程度
-- ============================================
CREATE TABLE IF NOT EXISTS `express_ledger` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id` INT NOT NULL COMMENT '所属用户ID（账号隔离）',
  `shop_id` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '店铺ID',
  `shop_name` VARCHAR(128) NOT NULL DEFAULT '' COMMENT '店铺名称',
  `order_no` VARCHAR(64) NOT NULL COMMENT '京东订单号（必填，创建后不可修改）',
  `goods_name` VARCHAR(255) NOT NULL DEFAULT '' COMMENT '商品名称',
  `buy_order_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '采购订单号（京巴士关联单）',
  `express_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递单号',
  `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '发货快递公司（对应 express_no）',
  `resend_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递单号',
  `resend_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）',
  `type` VARCHAR(16) NOT NULL DEFAULT '拒收' COMMENT '类型：拒收/补发/售后/其它（必填）',
  `status` VARCHAR(16) NOT NULL DEFAULT '待处理' COMMENT '状态：待处理/已处理/已完结（必填）',
  `urgency` VARCHAR(8) NOT NULL DEFAULT '低' COMMENT '紧急程度：低/中/高（默认低）',
  `notified` VARCHAR(16) NOT NULL DEFAULT '未通知' COMMENT '是否已通知：未通知/短信/客服/短信+客服',
  `remark` VARCHAR(200) NOT NULL DEFAULT '' COMMENT '备注（200字内）',
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_user_status` (`user_id`, `status`),
  KEY `idx_order_no` (`order_no`),
  KEY `idx_shop` (`shop_id`),
  KEY `idx_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='店铺快递补发拒收台账';

-- ============================================
-- 2. 订单表补充订单状态字段
-- 已存在时自动跳过，避免重复执行报 Duplicate column name
-- ============================================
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
SET @ddl = NULL;

-- ============================================
-- 3. 部署结果核验
-- 应返回 express_ledger 的 3 个补充字段及 order 的 order_status，共4行
-- ============================================
SELECT
  TABLE_NAME,
  COLUMN_NAME,
  COLUMN_TYPE,
  COLUMN_DEFAULT
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = DATABASE()
  AND (
    (TABLE_NAME = 'order' AND COLUMN_NAME = 'order_status')
    OR
    (TABLE_NAME = 'express_ledger' AND COLUMN_NAME IN ('express_company', 'resend_company', 'urgency'))
  )
ORDER BY TABLE_NAME, COLUMN_NAME;
