-- =====================================================
-- 智查查线上数据库首次部署（2026-11-26）
-- 适用情况：线上尚未创建 express_ledger，且尚未添加 order.order_status
-- 执行方式：在 MySQL Workbench 中打开本文件，整份执行一次
-- 注意：本脚本不删除、不修改、不清空任何已有业务数据
-- =====================================================

USE `zhichacha`;

-- 1. 创建店铺快递补发拒收台账表（已包含全部最新字段）
CREATE TABLE IF NOT EXISTS `express_ledger` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id` INT NOT NULL COMMENT '所属用户ID（账号隔离）',
  `shop_id` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '店铺ID',
  `shop_name` VARCHAR(128) NOT NULL DEFAULT '' COMMENT '店铺名称',
  `order_no` VARCHAR(64) NOT NULL COMMENT '京东订单号（必填，创建后不可修改）',
  `goods_name` VARCHAR(255) NOT NULL DEFAULT '' COMMENT '商品名称',
  `buy_order_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '采购订单号（京巴士关联单）',
  `express_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递单号',
  `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递公司（对应 express_no）',
  `resend_no` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递单号（补发件的快递单号）',
  `resend_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）',
  `type` VARCHAR(16) NOT NULL DEFAULT '拒收' COMMENT '类型: 拒收/补发/售后/其它（必填）',
  `status` VARCHAR(16) NOT NULL DEFAULT '待处理' COMMENT '状态: 待处理/已处理/已完结（必填）',
  `urgency` VARCHAR(8) NOT NULL DEFAULT '低' COMMENT '紧急程度: 低/中/高（默认低）',
  `notified` VARCHAR(16) NOT NULL DEFAULT '未通知' COMMENT '是否已通知: 未通知/短信/客服/短信+客服',
  `remark` VARCHAR(200) NOT NULL DEFAULT '' COMMENT '备注（200字内）',
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '日期（创建时间）',
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_user_status` (`user_id`, `status`),
  KEY `idx_order_no` (`order_no`),
  KEY `idx_shop` (`shop_id`),
  KEY `idx_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='店铺快递补发拒收台账';

-- 2. 订单表新增订单状态字段
ALTER TABLE `order`
  ADD COLUMN `order_status` VARCHAR(50) DEFAULT '' COMMENT '订单状态原文：如 待出库/已出库/已完成/已取消' AFTER `order_time`;

-- 3. 执行后核验：应看到 express_ledger 表及 order_status 字段
SHOW CREATE TABLE `express_ledger`;
SHOW COLUMNS FROM `order` LIKE 'order_status';
