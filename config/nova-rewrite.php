<?php

// 只填写本站差异插槽；默认网关、模型、采样、门禁词表与 3 档 WebP 尺寸全部继承自 inova/nova-rewrite 包。
// v1.4.0/v1.4.1 另提供以下可选扩展插槽（按需填入本数组即可，未填继承包默认）：
// - extra_meta_outlet_patterns：追加元报道指代腔正则
// - extra_first_person_verbs：追加第一人称实测/亲历动词
// - extra_placeholder_units：追加占位符单位
// - prompt_leak_allow_urls：布尔值，设为 true 时仅跳过 prompt_leak 中的裸 URL 检测
return [
    // 新站占位：开新站时按站点领域与读者画像改写
    'site_profile' => [
        'role' => 'Senior domain editor writing accurate, direct analysis.',
        'reader' => 'Informed US readers looking for verified facts and clear context.',
        'emphasize' => [],
        'avoid' => [],
        'tone' => 'Clear, direct, restrained, and factual.',
    ],
    'exempt_phrases' => [],
    'avoid_terms' => [],
    'structure_headings' => [],
    'extra_stock_phrases' => [],
    'extra_prompt_leaks' => [],
    'extra_vague_attributions' => [],
    'disabled_rules' => [],
];
