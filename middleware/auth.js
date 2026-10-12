const jwt = require('jsonwebtoken')
const pool = require('../config/db')

// JWT密钥，生产环境请使用环境变量
const SECRET_KEY = 'zhichacha2026secretkey'

module.exports = async (req, res, next) => {
  const authHeader = req.headers.authorization
  if (!authHeader) {
    return res.json({ code: 401, msg: '未登录，请先登录' })
  }

  const token = authHeader.split(' ')[1]
  if (!token) {
    return res.json({ code: 401, msg: 'token无效' })
  }

  try {
    const decoded = jwt.verify(token, SECRET_KEY)
    req.userId = decoded.userId

    // 校验账号实时状态：被停用（status=0）立即拒绝，即便是已签发的 token
    try {
      const [rows] = await pool.query('SELECT status FROM `user` WHERE id = ?', [decoded.userId])
      if (rows.length === 0) {
        return res.json({ code: 401, msg: '账号不存在，请重新登录' })
      }
      if (rows[0].status === 0) {
        return res.json({ code: 403, msg: '账号已停用，请联系管理员' })
      }
    } catch (dbErr) {
      // 数据库异常时不阻断请求，避免误伤（登录态仍以 JWT 为准）
      console.error('[auth] 校验账号状态失败:', dbErr.message)
    }

    next()
  } catch (err) {
    return res.json({ code: 401, msg: '登录已过期，请重新登录' })
  }
}

module.exports.SECRET_KEY = SECRET_KEY
