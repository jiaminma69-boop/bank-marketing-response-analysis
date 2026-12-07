-- =============================================
-- 银行营销响应分析 - SQL练习题
-- 数据集：bank（葡萄牙银行定期存款营销记录）
-- 表粒度：每一行 = 一次外呼通话记录
-- =============================================


-- 【题目1】整体认购率
-- 需求：全量通话中，成功认购(y='yes')的占比
SELECT
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    COUNT(*) AS total_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS overall_rate
FROM bank;


-- 【题目2】不同职业(job)的客户认购率，按认购率降序
SELECT
    job,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    COUNT(*) AS total_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
FROM bank
GROUP BY job
ORDER BY conv_rate DESC;


-- 【题目3】哪个月营销次数最多？哪个月转化率最高？
-- 思路：先按month聚合，再用RANK()全局排名
SELECT
    month,
    call_cnt,
    conv_rate,
    RANK() OVER (ORDER BY call_cnt DESC) AS rank_call,
    RANK() OVER (ORDER BY conv_rate DESC) AS rank_conv
FROM (
    SELECT
        month,
        COUNT(*) AS call_cnt,
        SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
    FROM bank
    GROUP BY month
) AS t_month;


-- 【题目4】上次营销结果(poutcome)不同的客户组，本次认购率对比
SELECT
    poutcome,
    COUNT(*) AS group_total,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
FROM bank
GROUP BY poutcome;


-- 【题目5】按婚姻状况(marital)分组，求每组年龄(age)的中位数
-- 注：原数据集无balance字段，用age代替练习窗口函数求中位数
-- 思路：组内ROW_NUMBER排序，取中间位置（偶数取两个中间值求平均）
SELECT
    marital,
    AVG(age) AS median_age
FROM (
    SELECT
        marital,
        age,
        ROW_NUMBER() OVER (PARTITION BY marital ORDER BY age) AS rn,
        COUNT(*) OVER (PARTITION BY marital) AS grp_cnt
    FROM bank
) AS t
WHERE rn IN ((grp_cnt + 1) / 2, (grp_cnt + 2) / 2)
GROUP BY marital;


-- 【题目6】被外呼超过3次(campaign>3)的客户，转化率是否更低？
-- 对比 campaign>3 vs campaign<=3
SELECT
    CASE WHEN campaign > 3 THEN '超过3次' ELSE '3次及以内' END AS call_tag,
    COUNT(*) AS total_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
FROM bank
GROUP BY call_tag;


-- 【题目7】年龄分桶（<30 / 30-45 / 45-60 / >60），各桶转化率
SELECT
    CASE
        WHEN age < 30 THEN '30岁以下'
        WHEN age >= 30 AND age < 45 THEN '30-45岁'
        WHEN age >= 45 AND age < 60 THEN '45-60岁'
        ELSE '60岁以上'
    END AS age_tag,
    COUNT(*) AS total_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
FROM bank
GROUP BY age_tag
ORDER BY conv_rate DESC;


-- 【题目8】有房贷(housing=yes)和没房贷的客户，转化率差多少
SELECT
    housing,
    COUNT(*) AS total_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) AS yes_cnt,
    SUM(CASE WHEN y = 'yes' THEN 1 ELSE 0 END) * 1.0 / COUNT(*) AS conv_rate
FROM bank
GROUP BY housing;


-- 【题目9】每月营销量的环比变化率（LAG窗口函数）
-- MySQL写法：STR_TO_DATE解析英文月份缩写为日期，用于排序
-- SQLite写法需用CASE映射月份数字（见下方注释版）
SELECT
    month,
    month_cnt,
    last_month_cnt,
    ROUND((month_cnt - last_month_cnt) * 1.0 / last_month_cnt, 4) AS mom_rate
FROM (
    SELECT
        month,
        month_cnt,
        LAG(month_cnt) OVER (ORDER BY dt) AS last_month_cnt
    FROM (
        SELECT
            month,
            COUNT(*) AS month_cnt,
            -- MySQL：直接解析英文月份
            STR_TO_DATE(CONCAT('2024-', month, '-01'), '%Y-%b-%d') AS dt
            -- SQLite替代写法（取消注释用）：
            -- CASE month
            --     WHEN 'jan' THEN 1 WHEN 'feb' THEN 2 WHEN 'mar' THEN 3
            --     WHEN 'apr' THEN 4 WHEN 'may' THEN 5 WHEN 'jun' THEN 6
            --     WHEN 'jul' THEN 7 WHEN 'aug' THEN 8 WHEN 'sep' THEN 9
            --     WHEN 'oct' THEN 10 WHEN 'nov' THEN 11 WHEN 'dec' THEN 12
            -- END AS month_num
        FROM bank
        GROUP BY month
    ) AS t1
) AS t2
ORDER BY dt;


-- 【题目10】之前营销成功(poutcome=success)但本次未认购(y=no)的客户名单
-- 注意：表是通话粒度，同一客户可能有多条记录，需DISTINCT去重
-- default是MySQL保留字，必须用反引号包起来
SELECT DISTINCT
    age, job, marital, education, `default`, housing, loan
FROM bank
WHERE poutcome = 'success'
  AND y = 'no';


-- =============================================
-- 关键知识点总结
-- =============================================
-- 1. 整数除法：乘1.0转小数，否则只出整数
-- 2. COUNT(CASE WHEN...)：统计满足条件的行数（NULL被忽略）
--    SUM(CASE WHEN...THEN 1 ELSE 0 END)：等价写法
-- 3. SELECT别名不能在同一层SELECT中复用，需嵌套子查询或CTE
-- 4. WHERE不能用SELECT别名，ORDER BY可以
-- 5. RANK() vs ROW_NUMBER() vs DENSE_RANK()
-- 6. LAG()取上一行，LEAD()取下一行（环比/同比）
-- 7. CASE两种写法：CASE 字段 WHEN 值（等值）/ CASE WHEN 条件（范围）
-- 8. GROUP BY用于聚合统计，明细筛选用WHERE + DISTINCT
-- 9. 表粒度是通话记录，不是客户，做客户名单需去重
-- 10. default是MySQL保留字，字段名需反引号 `default`
