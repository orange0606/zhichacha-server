-- =====================================================
-- 店铺快递补发拒收台账 表结构
-- 库: zhichacha  表: express_ledger
-- 说明: 仅交付迁移文件，请自行在 MySQL 执行（不会自动建表）
-- 归属: 通过 user_id 隔离，查询自己账号下所有店铺的台账
-- =====================================================

CREATE TABLE IF NOT EXISTS `express_ledger` (
  `id`           INT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '主键',
  `user_id`      INT NOT NULL COMMENT '所属用户ID（账号隔离）',
  `shop_id`      VARCHAR(64)  NOT NULL DEFAULT '' COMMENT '店铺ID',
  `shop_name`    VARCHAR(128) NOT NULL DEFAULT '' COMMENT '店铺名称',
  `order_no`     VARCHAR(64)  NOT NULL COMMENT '京东订单号（必填，创建后不可修改）',
  `goods_name`   VARCHAR(255) NOT NULL DEFAULT '' COMMENT '商品名称',
  `buy_order_no` VARCHAR(64)  NOT NULL DEFAULT '' COMMENT '采购订单号（京巴士关联单）',
  `express_no`   VARCHAR(64)  NOT NULL DEFAULT '' COMMENT '快递单号',
  `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递公司（对应 express_no）',
  `resend_no`    VARCHAR(64)  NOT NULL DEFAULT '' COMMENT '补发快递单号（补发件的快递单号）',
  `resend_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）',
  `type`         VARCHAR(16)  NOT NULL DEFAULT '拒收' COMMENT '类型: 拒收/补发/售后/其它（必填）',
  `status`       VARCHAR(16)  NOT NULL DEFAULT '待处理' COMMENT '状态: 待处理/已处理/已完结（必填）',
  `urgency`      VARCHAR(8)   NOT NULL DEFAULT '低' COMMENT '紧急程度: 低/中/高（默认低）',
  `notified`     VARCHAR(16)  NOT NULL DEFAULT '未通知' COMMENT '是否已通知: 未通知/短信/客服/短信+客服',
  `remark`       VARCHAR(200) NOT NULL DEFAULT '' COMMENT '备注（200字内）',
  `created_at`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '日期（创建时间）',
  `updated_at`   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  KEY `idx_user` (`user_id`),
  KEY `idx_user_status` (`user_id`, `status`),
  KEY `idx_order_no` (`order_no`),
  KEY `idx_shop` (`shop_id`),
  KEY `idx_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci COMMENT='店铺快递补发拒收台账';

-- =====================================================
-- 若此前已建过 express_ledger 表（CREATE IF NOT EXISTS 不会补列），
-- 请单独执行下面三条 ALTER 补列（每条仅执行一次，重复执行会报 duplicate column）：
-- =====================================================
-- ALTER TABLE `express_ledger` ADD COLUMN `express_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '快递公司（对应 express_no）' AFTER `express_no`;
-- ALTER TABLE `express_ledger` ADD COLUMN `resend_company` VARCHAR(64) NOT NULL DEFAULT '' COMMENT '补发快递公司（对应 resend_no）' AFTER `resend_no`;
-- ALTER TABLE `express_ledger` ADD COLUMN `urgency` VARCHAR(8) NOT NULL DEFAULT '低' COMMENT '紧急程度: 低/中/高（默认低）' AFTER `status`;