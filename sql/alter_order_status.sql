-- 订单表新增订单状态字段（插件采集后随 /order/batchAdd 写入）
-- 已取消订单覆盖规则由 routes/order.js 控制：仅已有记录才覆盖为已取消，首次出现的已取消订单不入库
ALTER TABLE `order`
  ADD COLUMN `order_status` VARCHAR(50) DEFAULT '' COMMENT '订单状态原文：如 待出库/已出库/已完成/已取消' AFTER `order_time`;
