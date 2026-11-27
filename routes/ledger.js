const express = require('express')
const router = express.Router()
const pool = require('../config/db')
const auth = require('../middleware/auth')

// 台账枚举（与前端保持一致）
const TYPES = ['拒收', '补发', '售后', '其它']
const STATUSES = ['待处理', '已处理', '已完结']
const NOTIFIED = ['未通知', '短信', '客服', '短信+客服']
const URGENCIES = ['低', '中', '高']

// 校验枚举值，非法返回 null
function pickEnum(val, list, fallback) {
  if (val === undefined || val === null || val === '') return fallback
  return list.indexOf(val) !== -1 ? val : null
}

// 列表：tab=unfinished(待处理+已处理)/finished(已完结)/all；支持关键词/店铺/类型/状态筛选 + 分页；未完结按高/中/低紧急程度及创建时间正序，其余页签按创建时间倒序
router.get('/list', auth, async (req, res) => {
  try {
    const tab = req.query.tab || 'unfinished'
    const page = Math.max(1, parseInt(req.query.page) || 1)
    const pageSize = Math.min(100, Math.max(1, parseInt(req.query.pageSize) || 20))
    const keyword = (req.query.keyword || '').trim()
    const shopId = (req.query.shopId || '').trim()
    const type = (req.query.type || '').trim()
    const status = (req.query.status || '').trim()
    const urgency = (req.query.urgency || '').trim()

    const where = ['user_id = ?']
    const params = [req.userId]
    if (tab === 'unfinished') where.push("status IN ('待处理','已处理')")
    else if (tab === 'finished') where.push("status = '已完结'")
    if (shopId) { where.push('shop_id = ?'); params.push(shopId) }
    if (type && TYPES.indexOf(type) !== -1) { where.push('type = ?'); params.push(type) }
    if (status && STATUSES.indexOf(status) !== -1) { where.push('status = ?'); params.push(status) }
    if (urgency && URGENCIES.indexOf(urgency) !== -1) { where.push('urgency = ?'); params.push(urgency) }
    if (keyword) {
      where.push('(order_no LIKE ? OR goods_name LIKE ? OR buy_order_no LIKE ? OR express_no LIKE ? OR resend_no LIKE ? OR shop_name LIKE ? OR express_company LIKE ? OR resend_company LIKE ?)')
      const like = '%' + keyword + '%'
      params.push(like, like, like, like, like, like, like, like)
    }
    const whereSql = where.join(' AND ')
    // 未完结优先处理高紧急程度及较早创建的记录；已完结和全部保持最新创建优先
    const orderSql = tab === 'unfinished'
      ? "CASE urgency WHEN '高' THEN 0 WHEN '中' THEN 1 ELSE 2 END ASC, created_at ASC, id ASC"
      : 'created_at DESC, id DESC'

    const [cnt] = await pool.query('SELECT COUNT(*) AS total FROM express_ledger WHERE ' + whereSql, params)
    const [rows] = await pool.query(
      'SELECT * FROM express_ledger WHERE ' + whereSql + ' ORDER BY ' + orderSql + ' LIMIT ? OFFSET ?',
      params.concat([pageSize, (page - 1) * pageSize])
    )
    res.json({ code: 0, data: { list: rows, total: cnt[0].total, page, pageSize } })
  } catch (err) {
    console.error('台账列表错误:', err)
    res.json({ code: -1, msg: '获取台账失败' })
  }
})

// 各 tab 计数（用于顶部统计卡）；可选shopId与列表店铺筛选保持一致，不传仍统计全部店铺
router.get('/counts', auth, async (req, res) => {
  try {
    const shopId = String(req.query.shopId || '').trim()
    const where = ['user_id = ?']
    const params = [req.userId]
    if (shopId) { where.push('shop_id = ?'); params.push(shopId) }
    const [rows] = await pool.query(
      'SELECT status, COUNT(*) AS n FROM express_ledger WHERE ' + where.join(' AND ') + ' GROUP BY status',
      params
    )
    const map = { '待处理': 0, '已处理': 0, '已完结': 0 }
    rows.forEach(r => { map[r.status] = r.n })
    res.json({ code: 0, data: { unfinished: map['待处理'] + map['已处理'], finished: map['已完结'], all: map['待处理'] + map['已处理'] + map['已完结'], pending: map['待处理'], done: map['已处理'] } })
  } catch (err) {
    console.error('台账计数错误:', err)
    res.json({ code: -1, msg: '获取台账计数失败' })
  }
})

// 订单号自动回填：查智查查订单（限当前用户店铺），返回店铺/商品名
router.get('/lookup', auth, async (req, res) => {
  try {
    const orderNo = (req.query.orderNo || '').trim()
    if (!orderNo) return res.json({ code: -1, msg: '缺少订单号' })
    const [shops] = await pool.query('SELECT shop_id FROM shop WHERE user_id = ?', [req.userId])
    if (!shops.length) return res.json({ code: 0, data: null })
    const ids = shops.map(s => s.shop_id)
    const [rows] = await pool.query(
      'SELECT shop_id, shop_name, order_no, goods_name FROM `order` WHERE order_no = ? AND shop_id IN (?) LIMIT 1',
      [orderNo, ids]
    )
    res.json({ code: 0, data: rows.length ? rows[0] : null })
  } catch (err) {
    console.error('台账订单回填错误:', err)
    res.json({ code: -1, msg: '查询订单信息失败' })
  }
})

// 新增：必填 订单号/类型/状态；订单号创建后不可改
router.post('/add', auth, async (req, res) => {
  try {
    const b = req.body || {}
    const orderNo = String(b.order_no || '').trim()
    if (!orderNo) return res.json({ code: -1, msg: '订单号不能为空' })
    const type = pickEnum(b.type, TYPES, '拒收')
    const status = pickEnum(b.status, STATUSES, '待处理')
    const notified = pickEnum(b.notified, NOTIFIED, '未通知')
    const urgency = pickEnum(b.urgency, URGENCIES, '低')
    if (type === null) return res.json({ code: -1, msg: '类型不合法' })
    if (status === null) return res.json({ code: -1, msg: '状态不合法' })
    if (notified === null) return res.json({ code: -1, msg: '通知方式不合法' })
    if (urgency === null) return res.json({ code: -1, msg: '紧急程度不合法' })
    const remark = String(b.remark || '').slice(0, 200)

    let shopId = String(b.shop_id || '').trim()
    let shopName = String(b.shop_name || '').trim()
    if (shopId) {
      const [own] = await pool.query('SELECT shop_name FROM shop WHERE user_id = ? AND shop_id = ?', [req.userId, shopId])
      if (!own.length) return res.json({ code: -1, msg: '店铺不存在或无权操作' })
      if (!shopName) shopName = own[0].shop_name
    }

    // 同一用户的同一订单号，每种类型只允许新增一次；已完结记录同样参与查重
    const [duplicates] = await pool.query(
      'SELECT id FROM express_ledger WHERE user_id = ? AND order_no = ? AND type = ? LIMIT 1',
      [req.userId, orderNo, type]
    )
    if (duplicates.length) return res.json({ code: -1, msg: '该订单号已存在“' + type + '”类型台账，不能重复新增' })

    await pool.query(
      'INSERT INTO express_ledger (user_id, shop_id, shop_name, order_no, goods_name, buy_order_no, express_no, express_company, resend_no, resend_company, type, status, urgency, notified, remark) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
      [req.userId, shopId, shopName, orderNo, String(b.goods_name || '').slice(0, 255), String(b.buy_order_no || '').slice(0, 64), String(b.express_no || '').slice(0, 64), String(b.express_company || '').slice(0, 64), String(b.resend_no || '').slice(0, 64), String(b.resend_company || '').slice(0, 64), type, status, urgency, notified, remark]
    )
    res.json({ code: 0, msg: '新增台账成功' })
  } catch (err) {
    if (err && err.code === 'ER_DUP_ENTRY') return res.json({ code: -1, msg: '该订单号已存在相同类型台账，不能重复新增' })
    console.error('新增台账错误:', err)
    res.json({ code: -1, msg: '新增台账失败: ' + err.message })
  }
})

// 编辑：订单号不可修改（忽略传入的 order_no）；其余字段可改
router.post('/edit', auth, async (req, res) => {
  try {
    const b = req.body || {}
    const id = parseInt(b.id)
    if (!id) return res.json({ code: -1, msg: '缺少记录ID' })
    const [own] = await pool.query('SELECT id FROM express_ledger WHERE id = ? AND user_id = ?', [id, req.userId])
    if (!own.length) return res.json({ code: -1, msg: '记录不存在或无权操作' })
    const type = pickEnum(b.type, TYPES, null)
    const status = pickEnum(b.status, STATUSES, null)
    const notified = pickEnum(b.notified, NOTIFIED, null)
    const urgency = pickEnum(b.urgency, URGENCIES, null)
    if (type === null) return res.json({ code: -1, msg: '类型不合法' })
    if (status === null) return res.json({ code: -1, msg: '状态不合法' })
    if (notified === null) return res.json({ code: -1, msg: '通知方式不合法' })
    if (urgency === null) return res.json({ code: -1, msg: '紧急程度不合法' })

    let shopId = String(b.shop_id || '').trim()
    let shopName = String(b.shop_name || '').trim()
    if (shopId) {
      const [s] = await pool.query('SELECT shop_name FROM shop WHERE user_id = ? AND shop_id = ?', [req.userId, shopId])
      if (!s.length) return res.json({ code: -1, msg: '店铺不存在或无权操作' })
      if (!shopName) shopName = s[0].shop_name
    }

    // 注意：order_no 不在 UPDATE 字段中，保证创建后不可修改
    await pool.query(
      'UPDATE express_ledger SET shop_id=?, shop_name=?, goods_name=?, buy_order_no=?, express_no=?, express_company=?, resend_no=?, resend_company=?, type=?, status=?, urgency=?, notified=?, remark=? WHERE id=? AND user_id=?',
      [shopId, shopName, String(b.goods_name || '').slice(0, 255), String(b.buy_order_no || '').slice(0, 64), String(b.express_no || '').slice(0, 64), String(b.express_company || '').slice(0, 64), String(b.resend_no || '').slice(0, 64), String(b.resend_company || '').slice(0, 64), type, status, urgency, notified, String(b.remark || '').slice(0, 200), id, req.userId]
    )
    res.json({ code: 0, msg: '修改台账成功' })
  } catch (err) {
    console.error('修改台账错误:', err)
    res.json({ code: -1, msg: '修改台账失败: ' + err.message })
  }
})

// 删除（前端需二次确认）
router.delete('/del', auth, async (req, res) => {
  try {
    const id = parseInt((req.body || {}).id)
    if (!id) return res.json({ code: -1, msg: '缺少记录ID' })
    const [own] = await pool.query('SELECT id FROM express_ledger WHERE id = ? AND user_id = ?', [id, req.userId])
    if (!own.length) return res.json({ code: -1, msg: '记录不存在或无权操作' })
    await pool.query('DELETE FROM express_ledger WHERE id = ? AND user_id = ?', [id, req.userId])
    res.json({ code: 0, msg: '删除台账成功' })
  } catch (err) {
    console.error('删除台账错误:', err)
    res.json({ code: -1, msg: '删除台账失败: ' + err.message })
  }
})

module.exports = router