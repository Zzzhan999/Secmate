## 这个 PR 做了什么

<!-- 一句话 -->

Closes #

## 改动类型

- [ ] 修 bug
- [ ] 新功能
- [ ] 重构（无行为变化）
- [ ] 文档 / 文案
- [ ] 数据库 schema 或迁移

## 自检

- [ ] `cd backend && pytest -q` 通过
- [ ] `cd frontend && npm run test` 通过
- [ ] `cd frontend && npm run lint` 通过
- [ ] 新增 / 修改的接口带测试（成功、参数错误、未登录、上游不可用）
- [ ] 涉及 Supabase 表的改动同时更新了 `database/schema.sql` 与 `database/migrations/*.sql`（迁移幂等）
- [ ] 没有提交 `.env`、密钥、真实目标数据、未授权样本

## 需要 reviewer 注意的地方

<!-- 有争议的取舍、还没覆盖的边界、可以下次再做的部分 -->
