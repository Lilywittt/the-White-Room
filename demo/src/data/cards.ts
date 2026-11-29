import { CardDef, RoleDef, TalentDef } from '../types/game'

export interface MemoryChapterMeta {
  key: string
  index: number
  title: string
}

export const MEMORY_CHAPTERS: MemoryChapterMeta[] = [
  {
    "key": "Episode-01",
    "index": 1,
    "title": "第一幕 · 苍白有瑕的囚笼"
  },
  {
    "key": "Episode-02",
    "index": 2,
    "title": "第二幕 · 铁锈晕染的喜欢"
  },
  {
    "key": "Episode-03",
    "index": 3,
    "title": "第三幕 · 二者难兼的希望"
  },
  {
    "key": "Episode-04",
    "index": 4,
    "title": "第四幕 · 无选择的糖"
  },
  {
    "key": "Episode-05",
    "index": 5,
    "title": "第五幕 · 墨色晕染的白纸"
  },
  {
    "key": "Episode-06",
    "index": 6,
    "title": "第六幕 · 光与暗的界限"
  },
  {
    "key": "Episode-07",
    "index": 7,
    "title": "第七幕 · 夜色喧嚣落幕"
  },
  {
    "key": "荒园木屋支线",
    "index": 8,
    "title": "支线 · 荒园与旧木屋"
  }
]

// 角色表：R01～R06 为原著首批 6 名正式角色，R07～R08 为补齐双人 4×2 轮抽的同院编号实验体
export const ROLES: RoleDef[] = [
  {
    "id": "R01",
    "code": "R01",
    "name": "51号 · 单小林",
    "isCoreTestRole": true,
    "startingStamina": 45,
    "startingSanity": 70,
    "startingResources": {
      "clue": 2
    },
    "tags": [
      "truth"
    ],
    "passive": {
      "onGainBonusTagTrigger": {
        "tag": "truth",
        "reward": {
          "clue": 1
        }
      },
      "onPlayTagTriggers": [
        {
          "tags": [
            "truth"
          ],
          "includeSelf": false,
          "reward": {
            "clue": 1
          }
        }
      ]
    },
    "quote": "我才不是什么实验体。至少，我要取回自己不再记得的一切。"
  },
  {
    "id": "R02",
    "code": "R02",
    "name": "52号 · 单小伊",
    "isCoreTestRole": true,
    "startingStamina": 42,
    "startingSanity": 80,
    "startingAttributes": {
      "compute": 1
    },
    "tags": [
      "psy"
    ],
    "passive": {
      "anyTagDiscounts": [
        {
          "tags": [
            "psy",
            "bond"
          ],
          "amount": 2
        }
      ]
    },
    "quote": "不用假装想起来啦，心灵和心灵之间是不一样的，我肯定你就是哥哥。"
  },
  {
    "id": "R03",
    "code": "R03",
    "name": "53号 · 单小喵",
    "isCoreTestRole": true,
    "startingStamina": 44,
    "startingSanity": 55,
    "startingAttributes": {
      "freedom": 1
    },
    "tags": [
      "bond"
    ],
    "passive": {
      "standardActionDiscounts": {
        "scout_route": 4,
        "sabotage": 4
      },
      "onSanityLostGainStamina": 3
    },
    "quote": "生在这里，长在这里。医生弄得我很痛，可我也想看看外面的天。"
  },
  {
    "id": "R04",
    "code": "R04",
    "name": "前代实验体 · 珂珂",
    "isCoreTestRole": true,
    "startingStamina": 38,
    "startingSanity": 75,
    "startingAttributes": {
      "compute": 2,
      "physique": -1
    },
    "tags": [
      "psy"
    ],
    "activeAction": {
      "resourcesSpend": {
        "psy": 2
      },
      "lookTopPickOne": 2
    },
    "quote": "外面的世界究竟是什么样子的呢？亲自出去看，一定和书本上大不一样吧。"
  },
  {
    "id": "R05",
    "code": "R05",
    "name": "17号 · 诗琪",
    "isCoreTestRole": true,
    "startingStamina": 46,
    "startingSanity": 65,
    "tags": [
      "trust"
    ],
    "passive": {
      "buildRelationTrustDiscount": 1,
      "onPlayTagTriggers": [
        {
          "tags": [
            "trust"
          ],
          "includeSelf": false,
          "reward": {
            "trust": 1
          }
        }
      ]
    },
    "quote": "踏出这一步，把过去留在身后，两个小家伙就能在阳光下平安长大了吧。"
  },
  {
    "id": "R06",
    "code": "R06",
    "name": "119年出逃者 · 小丑面具",
    "isCoreTestRole": true,
    "startingStamina": 34,
    "startingSanity": 75,
    "startingAttributes": {
      "scheme": 2
    },
    "tags": [
      "scheme"
    ],
    "passive": {
      "onSchemeOrAdvanceChaosGainHazard": 1
    },
    "quote": "面具戴得越滑稽越没人当真，等他们回过神来，地底早就烧成一片了。"
  },
  {
    "id": "R07",
    "code": "R07",
    "name": "29号 · 外勤记录体",
    "startingStamina": 44,
    "startingSanity": 78,
    "startingAttributes": {
      "perception": 1
    },
    "tags": [
      "outside"
    ],
    "passive": {
      "onPlayTagTriggers": [
        {
          "tags": [
            "outside"
          ],
          "includeSelf": false,
          "reward": {
            "sanity": 4,
            "stamina": 1
          }
        }
      ]
    },
    "quote": "车窗外的霓虹一闪而过，我把每一块路牌都默默记在了心里。"
  },
  {
    "id": "R08",
    "code": "R08",
    "name": "41号 · 旧馆整理体",
    "startingStamina": 45,
    "startingSanity": 70,
    "startingAttributes": {
      "physique": 1
    },
    "startingResources": {
      "clue": 1
    },
    "tags": [
      "item"
    ],
    "passive": {
      "anyTagDiscounts": [
        {
          "tags": [
            "item",
            "place"
          ],
          "amount": 2
        }
      ]
    },
    "quote": "别人丢在角落里的旧物件，拼凑起来就是整座白屋的平面图。"
  }
]

// 天赋表：T01～T14 共 14 张原著正式天赋
export const TALENTS: TalentDef[] = [
  {
    "id": "T01",
    "code": "T01",
    "name": "熬过观察期的底子",
    "tags": [],
    "effect": {
      "attributes": {
        "physique": 3
      },
      "resourcesGain": {
        "stamina": 8
      }
    },
    "quote": "只要熬过最凶险的排异期，连冰凉的白粥都能多喝两碗。"
  },
  {
    "id": "T02",
    "code": "T02",
    "name": "高频脑波回路",
    "tags": [
      "psy"
    ],
    "effect": {
      "attributes": {
        "compute": 2
      },
      "resourcesGain": {
        "psy": 4
      }
    },
    "quote": "闭上眼睛，黑暗里浮起星辰般的光晕，那是另一个人的思绪。"
  },
  {
    "id": "T03",
    "code": "T03",
    "name": "讨巧的言谈分寸",
    "tags": [
      "trust"
    ],
    "effect": {
      "attributes": {
        "charm": 1
      },
      "resourcesGain": {
        "trust": 4
      }
    },
    "quote": "顺着她的性子夸两句，收餐盘的脚步果然在床边多停了一会儿。"
  },
  {
    "id": "T04",
    "code": "T04",
    "name": "换班时的看守空隙",
    "tags": [
      "freedom"
    ],
    "effect": {
      "attributes": {
        "freedom": 2
      },
      "resourcesGain": {
        "opp": 1,
        "stamina": 4
      }
    },
    "quote": "走廊外的脚步声每天都会在正午安静一刻钟，那是属于我们的时间。"
  },
  {
    "id": "T05",
    "code": "T05",
    "name": "敏锐的声波辨析",
    "tags": [
      "clue"
    ],
    "effect": {
      "attributes": {
        "perception": 1
      },
      "resourcesGain": {
        "clue": 4
      }
    },
    "quote": "声波也是波，哪怕隔着走廊拐角，他们的窃窃私语也逃不过耳朵。"
  },
  {
    "id": "T06",
    "code": "T06",
    "name": "暗藏心底的后手",
    "tags": [
      "scheme"
    ],
    "effect": {
      "attributes": {
        "scheme": 2
      },
      "resourcesGain": {
        "hazard": 4
      }
    },
    "quote": "每个病房的仪器都很昂贵，真想逼他们回头，办法其实比想象中多。"
  },
  {
    "id": "T07",
    "code": "T07",
    "name": "阿尔贝区初步修复",
    "tags": [
      "truth"
    ],
    "effect": {
      "resourcesGain": {
        "stamina": 8
      },
      "drawCards": 3
    },
    "quote": "手术刀抹去了大片过往，却也在脑海深处撬开了一道透光的缝。"
  },
  {
    "id": "T08",
    "code": "T08",
    "name": "带痛闪回的碎影",
    "tags": [
      "truth",
      "clue"
    ],
    "effect": {
      "sanitySpend": 10,
      "attributes": {
        "perception": 1
      },
      "resourcesGain": {
        "stamina": 6
      },
      "drawCards": 2
    },
    "quote": "那些记忆片段就像纷飞的碎叶，一伸手去抓，脑仁便跟着针扎似的疼。"
  },
  {
    "id": "T09",
    "code": "T09",
    "name": "隔墙传来的敲击声",
    "tags": [
      "bond"
    ],
    "effect": {
      "bondGain": 15,
      "attributes": {
        "freedom": 1
      },
      "resourcesGain": {
        "stamina": 6
      },
      "drawCards": 1
    },
    "quote": "笃笃两声轻响从隔壁墙面传来，原来这间白屋旁边还关着另一个人。"
  },
  {
    "id": "T10",
    "code": "T10",
    "name": "温顺样本的优待",
    "tags": [],
    "effect": {
      "expValue": 2,
      "bondLose": 15,
      "resourcesGain": {
        "stamina": 6
      }
    },
    "quote": "按时吃药，不再追问多余的事，大人们的脸色肉眼可见地温和下来。"
  },
  {
    "id": "T11",
    "code": "T11",
    "name": "重点看护名单",
    "tags": [
      "trust"
    ],
    "effect": {
      "resourcesGain": {
        "stamina": 6
      },
      "freeRelationCategory": "person_except_ye"
    },
    "quote": "比起随时会被处理掉的耗材，排在前列的编号总能分到几分额外的耐心。"
  },
  {
    "id": "T12",
    "code": "T12",
    "name": "旧日花园的印象",
    "tags": [
      "outside",
      "place"
    ],
    "effect": {
      "sanityGain": 10,
      "resourcesGain": {
        "stamina": 5
      },
      "freeRelationCategory": "place"
    },
    "quote": "指缝间漏下久违的阳光，泥土和青草的气味让人差点忘了身在何处。"
  },
  {
    "id": "T13",
    "code": "T13",
    "name": "内环特许通行牌",
    "tags": [
      "psy"
    ],
    "effect": {
      "resourcesGain": {
        "psy": 3,
        "stamina": 4
      },
      "advanceAuthority": 1
    },
    "quote": "原本严丝合缝的白墙向两侧滑开，通往环形中厅的道路第一次亮起绿灯。"
  },
  {
    "id": "T14",
    "code": "T14",
    "name": "熟记于心的送餐路线",
    "tags": [
      "place"
    ],
    "effect": {
      "attributes": {
        "physique": 1
      },
      "resourcesGain": {
        "stamina": 4
      },
      "lightOuterMapNodes": 1
    },
    "quote": "今天午饭比平时早到了十分钟，顺着推车滚轮的声音就能算清房间排布。"
  }
]

// 单卡表：C01～C90 共 90 张完整核心单卡
export const CARDS: CardDef[] = [
  {
    "id": "C01",
    "code": "C01",
    "name": "脑波谐振调幅",
    "pack": "base",
    "memoryQuote": "只要频率对得上，再微弱的念头也能在空旷的房间里激起回响。",
    "type": "blue",
    "cost": 10,
    "tags": [
      "psy"
    ],
    "passive": {
      "psyRateBonus": 1
    }
  },
  {
    "id": "C02",
    "code": "C02",
    "name": "玛茵之脑力场挂载",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "直径两米的玻璃容器里，粉红色的褶皱组织正无声地散发着空白力场。",
    "type": "blue",
    "cost": 15,
    "tags": [
      "psy",
      "place"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "passive": {
      "psyRateBonus": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C03",
    "code": "C03",
    "name": "无声八音盒调谐",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "哼唱戛然而止。她忽然发现，那只八音盒里从未发出过任何声音。",
    "type": "green",
    "cost": 6,
    "tags": [
      "psy",
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "resourcesGain": {
        "psy": 1
      }
    }
  },
  {
    "id": "C04",
    "code": "C04",
    "name": "五十顶点最短路",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "倒计时还剩六百秒，算下来连额头都在隐隐发烫。",
    "type": "green",
    "cost": 8,
    "tags": [
      "psy",
      "truth"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "peekTopBuyCount": 2
    }
  },
  {
    "id": "C05",
    "code": "C05",
    "name": "逆向脑波解码",
    "pack": "base",
    "memoryQuote": "既然正门被锁死，那就顺着他们留下的信号往回推。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "psy",
      "truth"
    ],
    "requirements": {
      "minTruth": 3
    },
    "blueAction": {
      "resourcesGain": {
        "clue": 1
      },
      "resourcesSpend": {
        "psy": 2
      },
      "drawCards": 1
    }
  },
  {
    "id": "C06",
    "code": "C06",
    "name": "力场单点收束",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "把整座大厅的力场全部收束在同一个人身上，屏蔽脑机也不是铁板一块。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "psy",
      "scheme"
    ],
    "requirements": {
      "minTruth": 3
    },
    "blueAction": {
      "sanitySpend": 6,
      "resourcesGain": {
        "psy": 2
      },
      "drawCards": 1
    }
  },
  {
    "id": "C07",
    "code": "C07",
    "name": "人海焦虑筛查",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "谁会用逐个比对脸孔那种笨拙的算法啊，先找出人群里最焦急的心跳就够了。",
    "type": "green",
    "cost": 13,
    "tags": [
      "psy",
      "outside"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "sanityGain": 5,
      "attributes": {
        "compute": 1,
        "perception": 1
      }
    }
  },
  {
    "id": "C08",
    "code": "C08",
    "name": "打落屏蔽装置",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "冰凉的地板上躺着那顶古怪的头戴装置，局势在这一秒彻底逆转。",
    "type": "red",
    "cost": 9,
    "tags": [
      "psy",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "psy": 2
      },
      "advanceChaos": 1
    }
  },
  {
    "id": "C09",
    "code": "C09",
    "name": "体面人的谈吐",
    "pack": "base",
    "memoryQuote": "只要顺着他们爱听的话往下讲，连铁门都会替你多开一条缝。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "trust"
    ],
    "passive": {
      "trustRateBonus": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C10",
    "code": "C10",
    "name": "复古钢笔的许诺",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "议员先生的耐心有限，光靠纸面上的玩具可融不到三期经费。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust"
    ],
    "immediateEffect": {
      "attributes": {
        "charm": 1
      },
      "resourcesGain": {
        "trust": 1
      }
    }
  },
  {
    "id": "C11",
    "code": "C11",
    "name": "顺水推舟的掌声",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "他本来就期待看到棋手计划成功，我只是往他心里的天平上轻轻吹了一口气。",
    "type": "green",
    "cost": 15,
    "tags": [
      "trust",
      "scheme"
    ],
    "requirements": {
      "minTag": {
        "tag": "psy",
        "count": 1
      }
    },
    "immediateEffect": {
      "attributes": {
        "scheme": 1
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C12",
    "code": "C12",
    "name": "病房私下默契",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我们都很清楚彼此在打什么算盘，这笔交易对谁都不亏。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "trust",
      "scheme"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 2
      }
    },
    "passive": {
      "autonomyCursorBonus": 1
    }
  },
  {
    "id": "C13",
    "code": "C13",
    "name": "熟客登门造访",
    "pack": "base",
    "memoryQuote": "不必每次都费力往外跑，只要你足够有用，大人们自己会推门进来。",
    "type": "blue",
    "cost": 15,
    "tags": [
      "trust",
      "freedom"
    ],
    "requirements": {
      "minPersonRelations": 1
    },
    "immediateEffect": {
      "extraAutonomyLimit": 1
    },
    "passive": {
      "onTrustTalkReward": {
        "stamina": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C14",
    "code": "C14",
    "name": "安全屋权限报备",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "整个区域的程序都要临时更新，毕竟得让上面那几位大人物安心。",
    "type": "green",
    "cost": 12,
    "tags": [
      "trust",
      "place"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 1
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C15",
    "code": "C15",
    "name": "三期追加研究金",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "高处的环形连廊上，两个体面人微笑着握了握手，决定了底下一群人的命运。",
    "type": "green",
    "cost": 21,
    "tags": [
      "trust",
      "outside"
    ],
    "requirements": {
      "minAuthority": 3
    },
    "immediateEffect": {
      "attributes": {
        "charm": 1,
        "physique": 2
      },
      "resourcesGain": {
        "stamina": 4
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C16",
    "code": "C16",
    "name": "特批外勤随行",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "甬道出口之外天光明媚，建筑阴影下停着一辆加长款跑车。",
    "type": "red",
    "cost": 12,
    "tags": [
      "trust",
      "outside",
      "event"
    ],
    "immediateEffect": {
      "sanityGain": 8,
      "resourcesGain": {
        "opp": 1
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C17",
    "code": "C17",
    "name": "走廊弧线测绘",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "病房外的走廊向左弯曲成一段圆弧，三岔路口的尽头一定藏着出口。",
    "type": "green",
    "cost": 8,
    "tags": [
      "clue"
    ],
    "immediateEffect": {
      "attributes": {
        "perception": 1
      },
      "resourcesGain": {
        "clue": 1
      }
    }
  },
  {
    "id": "C18",
    "code": "C18",
    "name": "趁乱摸清门禁",
    "pack": "base",
    "memoryQuote": "警报响起来的时候，连走廊尽头的红外探头都没人顾得上看一眼。",
    "type": "green",
    "cost": 9,
    "tags": [
      "clue",
      "place"
    ],
    "requirements": {
      "minChaos": 3
    },
    "immediateEffect": {
      "attributes": {
        "perception": 1
      },
      "resourcesGain": {
        "clue": 2
      }
    }
  },
  {
    "id": "C19",
    "code": "C19",
    "name": "失控工位检索",
    "pack": "base",
    "memoryQuote": "工位上的椅子东倒西歪，来不及锁屏的实验记录还亮在显示器中央。",
    "type": "green",
    "cost": 11,
    "tags": [
      "clue",
      "truth"
    ],
    "requirements": {
      "minChaos": 5
    },
    "immediateEffect": {
      "resourcesGain": {
        "clue": 4
      },
      "drawCards": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C20",
    "code": "C20",
    "name": "暗记送餐时刻表",
    "pack": "base",
    "memoryQuote": "把经过门前的每一串脚步声都在心里记下编号，总有派上用场的时候。",
    "type": "blue",
    "cost": 8,
    "tags": [
      "clue"
    ],
    "blueAction": {
      "resourcesSpend": {
        "clue": 1
      },
      "drawCards": 1
    }
  },
  {
    "id": "C21",
    "code": "C21",
    "name": "床底死角的试探",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "那里明明是视觉死角，她弯下腰的时候，却连半秒钟都没有犹豫。",
    "type": "green",
    "cost": 5,
    "tags": [
      "scheme"
    ],
    "immediateEffect": {
      "attributes": {
        "scheme": 1
      },
      "resourcesGain": {
        "hazard": 1
      }
    }
  },
  {
    "id": "C22",
    "code": "C22",
    "name": "引而不发的暗雷",
    "pack": "base",
    "memoryQuote": "沉住气把小动作攒到一块儿，等他们发觉不对劲时就来不及补救了。",
    "type": "green",
    "cost": 8,
    "tags": [
      "scheme"
    ],
    "requirements": {
      "minResource": {
        "resource": "hazard",
        "count": 6
      }
    },
    "immediateEffect": {
      "attributes": {
        "scheme": 1
      },
      "advanceChaos": 1
    }
  },
  {
    "id": "C23",
    "code": "C23",
    "name": "多点故障引爆",
    "pack": "base",
    "memoryQuote": "与其零敲碎打惹人警觉，不如挑最乱的那天把整条线路一起掐断。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "scheme",
      "place"
    ],
    "blueAction": {
      "burstResource": {
        "resource": "hazard",
        "min": 3,
        "max": 8,
        "staminaPerUnit": 2,
        "bonusDrawAtLeast": 6
      }
    }
  },
  {
    "id": "C24",
    "code": "C24",
    "name": "乖巧服药的假象",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "按时吞下白色小圆片，主动张开嘴让她检查舌底，看管自然会松动几分。",
    "type": "green",
    "cost": 5,
    "tags": [
      "freedom"
    ],
    "requirements": {
      "maxChaos": 4
    },
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      },
      "resourcesGain": {
        "opp": 1
      }
    }
  },
  {
    "id": "C25",
    "code": "C25",
    "name": "双轨升降甬道",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "舱门在身后安静合拢，它不仅能上下升降，还能沿着圆环水平滑行。",
    "type": "green",
    "cost": 7,
    "tags": [
      "freedom",
      "place"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": -1,
        "perception": 1,
        "physique": 1
      },
      "resourcesGain": {
        "clue": 2
      }
    }
  },
  {
    "id": "C26",
    "code": "C26",
    "name": "放风间隙的周旋",
    "pack": "base",
    "memoryQuote": "从病房走到中厅不过几分钟，足够看清三道门的锁孔和两个人的脸色。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "freedom"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "chooseOne": [
        {
          "id": "opt_0",
          "effect": {
            "resourcesGain": {
              "stamina": 3
            }
          }
        },
        {
          "id": "opt_1",
          "effect": {
            "resourcesGain": {
              "psy": 2
            }
          }
        },
        {
          "id": "opt_2",
          "effect": {
            "resourcesGain": {
              "trust": 1
            }
          }
        }
      ]
    }
  },
  {
    "id": "C27",
    "code": "C27",
    "name": "调虎离山的警报",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "给他们一个不得不立刻赶回病房查看的理由，走廊那头的空当就留出来了。",
    "type": "red",
    "cost": 8,
    "tags": [
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 3,
        "opp": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C28",
    "code": "C28",
    "name": "澄澈的心景推演",
    "pack": "base",
    "memoryQuote": "不急着去碰那些发烫的记忆碎片，先把眼前的棋盘一格格算清楚。",
    "type": "green",
    "cost": 9,
    "tags": [
      "sanity",
      "psy"
    ],
    "requirements": {
      "minSanity": 70
    },
    "immediateEffect": {
      "attributes": {
        "compute": 1,
        "perception": 1
      }
    }
  },
  {
    "id": "C29",
    "code": "C29",
    "name": "无懈可击的镇定",
    "pack": "base",
    "memoryQuote": "呼吸平稳，眼神温顺，连挑剔的主事人也找不出半点破绽。",
    "type": "green",
    "cost": 9,
    "tags": [
      "sanity",
      "trust"
    ],
    "requirements": {
      "minSanity": 70
    },
    "immediateEffect": {
      "resourcesGain": {
        "trust": 2
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C30",
    "code": "C30",
    "name": "碧蓝无垠的海平面",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "心感力场触碰到那片平静的海面，水底的小鱼轻轻搭上了我的指尖。",
    "type": "blue",
    "cost": 14,
    "tags": [
      "sanity",
      "bond"
    ],
    "requirements": {
      "minSanity": 85
    },
    "immediateEffect": {
      "bondGain": 10
    },
    "passive": {
      "nightHighSanityBonus": {
        "minSanity": 80,
        "staminaGain": 2,
        "bondGain": 3
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C31",
    "code": "C31",
    "name": "强行刺破遗忘",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我将心景幻成利刃刺向自己的脑海，鼻尖漫开温热的铁锈味。",
    "type": "red",
    "cost": 2,
    "tags": [
      "sanity",
      "event"
    ],
    "requirements": {
      "minSanity": 20
    },
    "immediateEffect": {
      "sanitySpend": 20,
      "resourcesGain": {
        "stamina": 4
      },
      "drawCards": 2
    }
  },
  {
    "id": "C32",
    "code": "C32",
    "name": "水箱中的屏息怒骂",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "被拎出水面的那一秒，与本能呼吸一并奔涌而出的，是嗓子里嘶哑的恨意。",
    "type": "red",
    "cost": 4,
    "tags": [
      "sanity",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "resourcesGain": {
        "psy": 2
      },
      "advanceChaos": 1
    }
  },
  {
    "id": "C33",
    "code": "C33",
    "name": "痛楚分担三分之一",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "痛觉并不会真的凭空消失，但知道身边有人陪着自己，总会好受一些吧。",
    "type": "red",
    "cost": 5,
    "tags": [
      "sanity",
      "bond",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "bondGain": 15,
      "resourcesGain": {
        "clue": 2,
        "psy": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C34",
    "code": "C34",
    "name": "电击鞭下的博弈",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "一无所有的我没什么可失去的，成果展示就在明天，急的人是你。",
    "type": "red",
    "cost": 3,
    "tags": [
      "sanity",
      "scheme",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "attributes": {
        "physique": -1
      },
      "resourcesGain": {
        "opp": 1,
        "trust": 2,
        "hazard": 3
      },
      "drawCards": 1
    }
  },
  {
    "id": "C35",
    "code": "C35",
    "name": "倒垂的双叉徽记",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "护士胸口别着一枚银色徽章，图案像一棵倒垂的树，枝桠向两边分岔。",
    "type": "green",
    "cost": 5,
    "tags": [
      "truth"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      },
      "peekTopBuyCount": 1
    }
  },
  {
    "id": "C36",
    "code": "C36",
    "name": "阁楼尘封的日记",
    "pack": "memory",
    "storyEpisode": "荒园木屋支线",
    "chapterIndex": 8,
    "memoryQuote": "十一年前的纸页微微发皱，写字的女孩子似乎很喜欢用‘但是’开头。",
    "type": "blue",
    "cost": 8,
    "tags": [
      "truth",
      "item"
    ],
    "immediateEffect": {
      "addSelfTokens": 1
    },
    "blueAction": {
      "drawCards": 1,
      "spendSelfTokens": 2
    },
    "passive": {
      "addSelfTokenOnVisitPanels": {
        "panelIds": [
          "wooden_cabin"
        ],
        "amount": 1
      },
      "onPlayTagTriggers": [
        {
          "tags": [
            "truth"
          ],
          "includeSelf": false,
          "addSelfTokens": 1
        }
      ]
    },
    "hasItemTokens": true,
    "tokenName": "书页"
  },
  {
    "id": "C37",
    "code": "C37",
    "name": "顺着边界的追问",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "只要有利于自我意识恢复的提问都被允许，那我就顺着禁制边界一寸寸往下问。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "truth",
      "clue"
    ],
    "requirements": {
      "minTruth": 3
    },
    "blueAction": {
      "lookTopPickOne": 2
    }
  },
  {
    "id": "C38",
    "code": "C38",
    "name": "三层嵌套的秘密",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "外圈关着耗材，中圈坐着管事的大人，最里面泡着那颗放大一切的大脑。",
    "type": "green",
    "cost": 12,
    "tags": [
      "truth",
      "place"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "drawCards": 1,
      "lightMapNodes": 1
    }
  },
  {
    "id": "C39",
    "code": "C39",
    "name": "棋手计划的底牌",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "我越努力配合实验，留下的脑波数据就越全，也就离被淘汰的那天越近。",
    "type": "green",
    "cost": 14,
    "tags": [
      "truth",
      "scheme"
    ],
    "requirements": {
      "minTruth": 4
    },
    "immediateEffect": {
      "attributes": {
        "compute": 1,
        "scheme": 1
      },
      "drawCards": 2
    }
  },
  {
    "id": "C40",
    "code": "C40",
    "name": "阿尔贝正交映射",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "他的自我意识与外部心感力场天然正交，调谐起来比所有人都少动一个维度。",
    "type": "blue",
    "cost": 14,
    "tags": [
      "truth",
      "psy"
    ],
    "requirements": {
      "minTruth": 4
    },
    "passive": {
      "onPlayTagTriggers": [
        {
          "tags": [
            "truth",
            "psy"
          ],
          "includeSelf": false,
          "chooseOne": [
            {
              "id": "c40_0",
              "effect": {
                "resourcesGain": {
                  "psy": 1
                }
              }
            },
            {
              "id": "c40_1",
              "effect": {
                "sanityGain": 5
              }
            }
          ]
        }
      ]
    },
    "vp": {
      "fixed": 2
    }
  },
  {
    "id": "C41",
    "code": "C41",
    "name": "应许之地的旧账",
    "pack": "memory",
    "storyEpisode": "Episode-07",
    "chapterIndex": 7,
    "memoryQuote": "爸爸脸上挂着持之以恒的笑，散尽手握的横财，去换再多钱也买不来的安宁。",
    "type": "green",
    "cost": 18,
    "tags": [
      "truth",
      "outside"
    ],
    "requirements": {
      "minTruth": 5
    },
    "immediateEffect": {
      "attributes": {
        "physique": 2,
        "charm": 1
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C42",
    "code": "C42",
    "name": "看穿白屋的裂隙",
    "pack": "base",
    "memoryQuote": "当所有谎言的线头都对上号时，这四面密不透风的白墙终于露出了裂缝。",
    "type": "blue",
    "cost": 16,
    "tags": [
      "truth"
    ],
    "requirements": {
      "minTruth": 6
    },
    "passive": {
      "globalCardDiscount": 2
    },
    "vp": {
      "fixed": 2
    }
  },
  {
    "id": "C43",
    "code": "C43",
    "name": "世界的零点",
    "pack": "memory",
    "storyEpisode": "Episode-07",
    "chapterIndex": 7,
    "memoryQuote": "手握笔墨的人抹去记忆走入幻梦，而一切故事最初的起点，都指向这间纯白的病房。",
    "type": "green",
    "cost": 22,
    "tags": [
      "truth",
      "bond"
    ],
    "requirements": {
      "minTruth": 7
    },
    "immediateEffect": {
      "expValue": 2,
      "bondGain": 15,
      "drawCards": 3
    },
    "vp": {
      "fixed": 4
    }
  },
  {
    "id": "C44",
    "code": "C44",
    "name": "冷漠的撇清",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "‘你觉得我应该在乎？’我歪了歪头，闭上眼睛不再看天花板上的投影。",
    "type": "green",
    "cost": 6,
    "tags": [
      "bond",
      "trust"
    ],
    "immediateEffect": {
      "bondLose": 10,
      "attributes": {
        "physique": 2
      },
      "resourcesGain": {
        "stamina": 3
      }
    }
  },
  {
    "id": "C45",
    "code": "C45",
    "name": "无选择的橘子糖",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我沉默地抿着嘴里的橘子味水果糖，假借了她的模样去讨大人们的欢心。",
    "type": "green",
    "cost": 8,
    "tags": [
      "bond",
      "psy"
    ],
    "immediateEffect": {
      "bondLose": 12,
      "attributes": {
        "compute": 1,
        "scheme": 1
      }
    }
  },
  {
    "id": "C46",
    "code": "C46",
    "name": "透明房里的双簧",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "六面透明的房间里，她把情绪冻在海面之下，麻木地照做了每一张纸条上的指令。",
    "type": "green",
    "cost": 9,
    "tags": [
      "bond",
      "trust"
    ],
    "immediateEffect": {
      "expValue": 1,
      "bondLose": 15,
      "resourcesGain": {
        "trust": 2
      }
    }
  },
  {
    "id": "C47",
    "code": "C47",
    "name": "叫我一声妹妹",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "这些天里你还从没这么叫过我呢。在他们推门进来之前，可以叫我一声妹妹吗？",
    "type": "green",
    "cost": 8,
    "tags": [
      "bond",
      "freedom"
    ],
    "requirements": {
      "maxChaos": 5
    },
    "immediateEffect": {
      "sanityGain": 6,
      "bondGain": 15,
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C48",
    "code": "C48",
    "name": "一墙之隔的夜聊",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "‘小林哥哥是夜猫子。’‘那小伊就是夜狗子。’隔着白墙，她嘻嘻笑了好久。",
    "type": "blue",
    "cost": 6,
    "tags": [
      "bond"
    ],
    "immediateEffect": {
      "bondGain": 10
    },
    "blueAction": {
      "sanityGain": 5,
      "bondGain": 10,
      "resourcesSpend": {
        "opp": 1
      }
    }
  },
  {
    "id": "C49",
    "code": "C49",
    "name": "跨越白墙的呼唤",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "一人留下引开看守，一人冲向阳光，原来我们各自都向对方隐瞒了一半计划。",
    "type": "red",
    "cost": 13,
    "tags": [
      "bond",
      "event"
    ],
    "immediateEffect": {
      "expValue": 1,
      "bondGain": 20,
      "resourcesGain": {
        "opp": 2
      }
    }
  },
  {
    "id": "C50",
    "code": "C50",
    "name": "通晓因果之力",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "‘给我们的超能力取个名字吧，就叫通晓因果之力如何！’隔壁传来一阵狂笑。",
    "type": "blue",
    "cost": 20,
    "tags": [
      "bond",
      "psy"
    ],
    "immediateEffect": {
      "bondGain": 10,
      "attributes": {
        "compute": 1
      }
    },
    "vp": {
      "perBond": 20,
      "multiplier": 1,
      "maxTotal": 5
    }
  },
  {
    "id": "C51",
    "code": "C51",
    "name": "二者难兼的希望",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "请带上我的希望跑出去，不要回头。",
    "type": "green",
    "cost": 25,
    "tags": [
      "bond",
      "freedom"
    ],
    "immediateEffect": {
      "bondGain": 12,
      "lightMapNodes": 1
    },
    "vp": {
      "perBond": 20,
      "multiplier": 1,
      "maxTotal": 5
    }
  },
  {
    "id": "C52",
    "code": "C52",
    "name": "无可取代的真实",
    "pack": "base",
    "memoryQuote": "无论过去属于谁，握在手心里这份温热的实感，就是我唯一的真实。",
    "type": "green",
    "cost": 24,
    "tags": [
      "bond",
      "truth"
    ],
    "requirements": {
      "minTag": {
        "tag": "bond",
        "count": 2
      }
    },
    "immediateEffect": {
      "sanityGain": 15,
      "bondGain": 15
    },
    "vp": {
      "fixed": 1,
      "perBond": 20,
      "multiplier": 1,
      "maxTotal": 6
    }
  },
  {
    "id": "C53",
    "code": "C53",
    "name": "spp-301 白色药瓶",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "觉得难受的时候就吃，要是停了药，连这几天刚发生的事也会忘得一干二净。",
    "type": "blue",
    "cost": 10,
    "tags": [
      "item",
      "sanity"
    ],
    "immediateEffect": {
      "addSelfTokens": 2
    },
    "blueAction": {
      "sanityGain": 10,
      "resourcesGain": {
        "stamina": 1
      },
      "spendSelfTokens": 1
    },
    "passive": {
      "addSelfTokenOnVisitPanels": {
        "panelIds": [
          "nurse",
          "liulan"
        ],
        "amount": 1
      }
    },
    "hasItemTokens": true,
    "tokenName": "药片"
  },
  {
    "id": "C54",
    "code": "C54",
    "name": "双头荧光调光笔",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "先把整个房间拧成全黑，再用白色笔尖在冷冰冰的墙上画满竖耳朵的兔子。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "item",
      "freedom"
    ],
    "blueAction": {
      "sanityGain": 6,
      "resourcesSpend": {
        "opp": 1
      },
      "addSelfTokens": 1
    },
    "hasItemTokens": true,
    "tokenName": "涂鸦",
    "vp": {
      "perSelfToken": 2,
      "multiplier": 1,
      "maxTotal": 4
    }
  },
  {
    "id": "C55",
    "code": "C55",
    "name": "木屋的树状吊坠",
    "pack": "memory",
    "storyEpisode": "荒园木屋支线",
    "chapterIndex": 8,
    "memoryQuote": "拂去凉亭石桌上的落叶与泥泞，吊坠的分岔轮廓与凹槽严丝合缝地扣在了一起。",
    "type": "green",
    "cost": 10,
    "tags": [
      "item",
      "place",
      "truth"
    ],
    "requirements": {
      "familiarWithPanelOrMinTag": {
        "panelId": "wooden_cabin",
        "tag": "place",
        "count": 2
      }
    },
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      },
      "salvageFromDiscard": 3
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C56",
    "code": "C56",
    "name": "海洋球儿童乐园",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "只要交了钱又不压坏设施，就算再长大一点，应该也还能钻进充气城堡里玩吧。",
    "type": "blue",
    "cost": 13,
    "tags": [
      "outside",
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 10
    },
    "passive": {
      "tagDiscounts": {
        "outside": 2
      },
      "onPlayTagTriggers": [
        {
          "tags": [
            "outside"
          ],
          "includeSelf": false,
          "reward": {
            "sanity": 4
          }
        }
      ]
    }
  },
  {
    "id": "C57",
    "code": "C57",
    "name": "环形走廊监控死角",
    "pack": "base",
    "memoryQuote": "探头每隔十二秒扫过走廊拐角，贴墙根走过去刚好能避开红光。",
    "type": "blue",
    "cost": 11,
    "tags": [
      "place",
      "clue"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1
      }
    },
    "passive": {
      "onLightMapNode": {
        "staminaGain": 2,
        "innerRingClueGain": 1
      }
    }
  },
  {
    "id": "C58",
    "code": "C58",
    "name": "无色泡沫清洁舱",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "温热的泡沫在狭窄舱室里漫涌又抽干，至少这几分钟不必面对外面的视线。",
    "type": "green",
    "cost": 8,
    "tags": [
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 5,
      "attributes": {
        "physique": 2
      }
    }
  },
  {
    "id": "C59",
    "code": "C59",
    "name": "广场汉堡与霓虹",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "咬下面包和肉饼的那一刻，窗里窗外仿佛隔着两个截然不同的世界。",
    "type": "red",
    "cost": 6,
    "tags": [
      "outside",
      "item",
      "event"
    ],
    "immediateEffect": {
      "sanityGain": 15,
      "resourcesGain": {
        "stamina": 4
      },
      "addAnyItemTokens": 1
    }
  },
  {
    "id": "C60",
    "code": "C60",
    "name": "十字路口的疏导",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "只要让赶时间的人多犹豫半秒，堵死在路口的贪心车流就会像冰块一样化开。",
    "type": "red",
    "cost": 9,
    "tags": [
      "outside",
      "psy",
      "event"
    ],
    "immediateEffect": {
      "expValue": 1,
      "sanityGain": 8
    }
  },
  {
    "id": "C61",
    "code": "C61",
    "name": "真空管里的羽毛",
    "pack": "base",
    "memoryQuote": "不准碰玻璃管，那就直接拍一下桌子底下好了，羽毛照样能弹起来。",
    "type": "green",
    "cost": 5,
    "tags": [
      "psy",
      "clue"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "psy": 2,
        "clue": 2
      }
    }
  },
  {
    "id": "C62",
    "code": "C62",
    "name": "车载边缘集群",
    "pack": "base",
    "memoryQuote": "跑车后备箱里装着远端运算集群，离开地底也能用边缘算力把信号接上。",
    "type": "green",
    "cost": 12,
    "tags": [
      "psy",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1,
        "freedom": 1
      }
    }
  },
  {
    "id": "C63",
    "code": "C63",
    "name": "屏蔽器过载冒烟",
    "pack": "base",
    "memoryQuote": "叮的一声脆响，头戴装备冒起一缕白烟，被他顺手丢到了脚边。",
    "type": "red",
    "cost": 12,
    "tags": [
      "psy",
      "scheme",
      "event"
    ],
    "requirements": {
      "minTag": {
        "tag": "psy",
        "count": 2
      }
    },
    "immediateEffect": {
      "drawCards": 1,
      "advanceChaos": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C64",
    "code": "C64",
    "name": "送餐顺序的偏爱",
    "pack": "base",
    "memoryQuote": "‘我知道你饿了，所以把今天的午饭往前调了调。’她放下餐盘轻声说。",
    "type": "green",
    "cost": 12,
    "tags": [
      "trust"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1,
        "charm": 1
      }
    }
  },
  {
    "id": "C65",
    "code": "C65",
    "name": "门口撞落的平板",
    "pack": "base",
    "memoryQuote": "墙面刚裂开一道门缝，两人撞了个满怀，平板和资料哗啦啦撒了一地。",
    "type": "red",
    "cost": 9,
    "tags": [
      "trust",
      "clue",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "trust": 2,
        "clue": 3
      }
    }
  },
  {
    "id": "C66",
    "code": "C66",
    "name": "舆论发酵的倒逼",
    "pack": "base",
    "memoryQuote": "长枪短炮堵满了十字星码头，满头大汗的负责人只能对着镜头频频弯腰。",
    "type": "red",
    "cost": 18,
    "tags": [
      "trust",
      "outside",
      "event"
    ],
    "requirements": {
      "minChaos": 4
    },
    "immediateEffect": {
      "advanceAuthority": 1,
      "advanceChaos": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C67",
    "code": "C67",
    "name": "右手掌纹门禁",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "墙上根本没有门锁，只要把护士姐姐的右手印上去，白墙就会自己向两边分开。",
    "type": "green",
    "cost": 5,
    "tags": [
      "clue",
      "place"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 3
      }
    }
  },
  {
    "id": "C68",
    "code": "C68",
    "name": "三岔路口的听音辨位",
    "pack": "base",
    "memoryQuote": "贴着冰凉的墙面数清脚步迈出的节拍，就能猜出他们今晚拐向了哪条岔路。",
    "type": "green",
    "cost": 11,
    "tags": [
      "clue",
      "freedom"
    ],
    "immediateEffect": {
      "attributes": {
        "perception": 1,
        "physique": 1
      }
    }
  },
  {
    "id": "C69",
    "code": "C69",
    "name": "空置的七间病房",
    "pack": "base",
    "memoryQuote": "路过走廊时我挨个留意了旁边的七个房间，里面已经没有活生生的气息了。",
    "type": "green",
    "cost": 12,
    "tags": [
      "clue",
      "place"
    ],
    "immediateEffect": {
      "lightMapNodes": 1
    }
  },
  {
    "id": "C70",
    "code": "C70",
    "name": "通风管线盲区",
    "pack": "base",
    "memoryQuote": "冷气顺着头顶窄小的格栅灌进来，螺丝松动的金属框正好能藏进半截铁丝。",
    "type": "green",
    "cost": 5,
    "tags": [
      "scheme",
      "place"
    ],
    "immediateEffect": {
      "attributes": {
        "scheme": 1
      },
      "resourcesGain": {
        "stamina": 1
      }
    }
  },
  {
    "id": "C71",
    "code": "C71",
    "name": "库房危化品移位",
    "pack": "base",
    "memoryQuote": "只要把那几箱贴着红标的试剂往暖气管道旁挪半寸，剩下的交给时间就够了。",
    "type": "green",
    "cost": 11,
    "tags": [
      "scheme"
    ],
    "immediateEffect": {
      "attributes": {
        "scheme": 2
      }
    }
  },
  {
    "id": "C72",
    "code": "C72",
    "name": "夜间巡检盲点",
    "pack": "base",
    "memoryQuote": "等走廊的灯光按时暗下去，白日里不敢多看的门牌都能借着微光摸清。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "clue",
      "freedom"
    ],
    "blueAction": {
      "resourcesGain": {
        "clue": 2
      },
      "resourcesSpend": {
        "opp": 1
      }
    }
  },
  {
    "id": "C73",
    "code": "C73",
    "name": "备用线路暗接",
    "pack": "base",
    "memoryQuote": "把检修面板底下的排线悄悄跨接一格，值班室屏幕上的异常提示就会慢上半拍。",
    "type": "blue",
    "cost": 8,
    "tags": [
      "scheme",
      "item"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 2
      }
    },
    "blueAction": {
      "resourcesGain": {
        "stamina": 2
      },
      "resourcesSpend": {
        "hazard": 2
      },
      "drawCards": 1
    }
  },
  {
    "id": "C74",
    "code": "C74",
    "name": "紧急闸刀封锁",
    "pack": "base",
    "memoryQuote": "扳下红色的紧急闸刀，十二扇厚重的合金闸门沿着导轨轰然合拢。",
    "type": "red",
    "cost": 15,
    "tags": [
      "scheme",
      "place",
      "event"
    ],
    "immediateEffect": {
      "advanceChaos": 2
    }
  },
  {
    "id": "C75",
    "code": "C75",
    "name": "甬道拐角的截留",
    "pack": "base",
    "memoryQuote": "手推车的轮子骨碌碌滚过拐角，趁舱门还没合上，闪身就能卡进视野盲区。",
    "type": "red",
    "cost": 6,
    "tags": [
      "freedom",
      "clue",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "opp": 2,
        "clue": 2
      }
    }
  },
  {
    "id": "C76",
    "code": "C76",
    "name": "睡前温牛奶",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "‘喝吧，助眠的，要加糖我这里有。’我低着头沉默抿着微烫的牛奶，把脸埋进阴影里。",
    "type": "green",
    "cost": 5,
    "tags": [
      "sanity",
      "item"
    ],
    "requirements": {
      "maxChaos": 4
    },
    "immediateEffect": {
      "sanityGain": 10,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C77",
    "code": "C77",
    "name": "井然有序的复盘",
    "pack": "base",
    "memoryQuote": "只要不让恐惧把脑子搅乱，他们随口漏出的每一句话都能拼成完整的地图。",
    "type": "green",
    "cost": 10,
    "tags": [
      "sanity",
      "clue"
    ],
    "requirements": {
      "minSanity": 80
    },
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      },
      "drawCards": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C78",
    "code": "C78",
    "name": "冰凉地板的祈祷",
    "pack": "memory",
    "storyEpisode": "Episode-07",
    "chapterIndex": 7,
    "memoryQuote": "折起双腿躺倒在冰凉的地板上，生平第一次合拢双手，记忆的气泡在深海里啪然绽开。",
    "type": "red",
    "cost": 3,
    "tags": [
      "sanity",
      "outside",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "resourcesGain": {
        "clue": 3
      },
      "drawCards": 1
    }
  },
  {
    "id": "C79",
    "code": "C79",
    "name": "四位机械密码锁",
    "pack": "memory",
    "storyEpisode": "荒园木屋支线",
    "chapterIndex": 8,
    "memoryQuote": "书架右上方的柜门微微晃着，四位密码不知何时已被拨到了七四五三。",
    "type": "green",
    "cost": 6,
    "tags": [
      "truth",
      "item"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 1
      },
      "drawCards": 1
    }
  },
  {
    "id": "C80",
    "code": "C80",
    "name": "阁楼的白裙全息影",
    "pack": "memory",
    "storyEpisode": "荒园木屋支线",
    "chapterIndex": 8,
    "memoryQuote": "眸光交汇的一瞬泛起蓝光，穿白短袖与百褶裙的少女投影冲她浅浅一笑，伸手指向门外。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "truth",
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 6
    },
    "passive": {
      "tagDiscounts": {
        "truth": 2
      }
    }
  },
  {
    "id": "C81",
    "code": "C81",
    "name": "单秋实的叛离旧闻",
    "pack": "memory",
    "storyEpisode": "Episode-07",
    "chapterIndex": 7,
    "memoryQuote": "那场狂野的能力者暴走曾让整个实验区天翻地覆，而带走十七号的人早已隐入人海。",
    "type": "green",
    "cost": 13,
    "tags": [
      "truth",
      "scheme"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 2
      },
      "drawCards": 1,
      "advanceChaos": 1
    }
  },
  {
    "id": "C82",
    "code": "C82",
    "name": "温顺的复诊配合",
    "pack": "base",
    "memoryQuote": "机械地咽下餐盘里的食物，只要不再反抗，大人们的视线就会很快移开。",
    "type": "green",
    "cost": 6,
    "tags": [
      "bond"
    ],
    "immediateEffect": {
      "bondLose": 10,
      "attributes": {
        "physique": 1,
        "freedom": 1
      }
    }
  },
  {
    "id": "C83",
    "code": "C83",
    "name": "浅紫红的单轨云翳",
    "pack": "memory",
    "storyEpisode": "Episode-07",
    "chapterIndex": 7,
    "memoryQuote": "印象里总有永不止息的单轨车环绕在窗外，把天边的云翳映成温暖的浅紫红色。",
    "type": "green",
    "cost": 8,
    "tags": [
      "bond",
      "outside"
    ],
    "requirements": {
      "maxChaos": 5
    },
    "immediateEffect": {
      "sanityGain": 8,
      "bondGain": 12,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C84",
    "code": "C84",
    "name": "玉米粒白粥",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "白粥里加了不少饱满的玉米粒，我以前或许真的很爱吃这个吧。",
    "type": "green",
    "cost": 3,
    "tags": [
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 4,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C85",
    "code": "C85",
    "name": "流形缓冲白墙",
    "pack": "base",
    "memoryQuote": "全力撞上去的一瞬，坚硬的白墙竟柔软凹陷下来，将身体稳稳包裹承接。",
    "type": "green",
    "cost": 6,
    "tags": [
      "place"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 2
      }
    }
  },
  {
    "id": "C86",
    "code": "C86",
    "name": "记录美好的 Memoria",
    "pack": "memory",
    "storyEpisode": "荒园木屋支线",
    "chapterIndex": 8,
    "memoryQuote": "博士说，它能在心情最美好的时刻把周围的一切记录下来，再也不会因时间流逝而忘掉。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "item",
      "outside"
    ],
    "immediateEffect": {
      "addSelfTokens": 2
    },
    "blueAction": {
      "bondGain": 5,
      "resourcesGain": {
        "stamina": 4
      },
      "spendSelfTokens": 1
    },
    "hasItemTokens": true,
    "tokenName": "影像"
  },
  {
    "id": "C87",
    "code": "C87",
    "name": "制剂室的备用贴片",
    "pack": "base",
    "memoryQuote": "微凉的金属贴片扣在额角，监视器上的波形便一点点平稳下来。",
    "type": "blue",
    "cost": 10,
    "tags": [
      "item",
      "place"
    ],
    "immediateEffect": {
      "addSelfTokens": 2
    },
    "blueAction": {
      "resourcesGain": {
        "psy": 2,
        "stamina": 2
      },
      "spendSelfTokens": 1
    },
    "hasItemTokens": true,
    "tokenName": "电极"
  },
  {
    "id": "C88",
    "code": "C88",
    "name": "夹层暗袋的搜集",
    "pack": "base",
    "memoryQuote": "往背包夹层里塞进零散的物件与耗材，不起眼的小东西到了紧要关头都能救命。",
    "type": "red",
    "cost": 5,
    "tags": [
      "item",
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "stamina": 3,
        "hazard": 2
      },
      "addAnyItemTokens": 1
    }
  },
  {
    "id": "C89",
    "code": "C89",
    "name": "恒温书房的藏书架",
    "pack": "base",
    "memoryQuote": "恒温系统静静运转了十一年，一排排木架上的书册连灰尘都没落多少。",
    "type": "blue",
    "cost": 11,
    "tags": [
      "place",
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1
      }
    },
    "passive": {
      "anyTagDiscounts": [
        {
          "tags": [
            "place",
            "item"
          ],
          "amount": 2
        }
      ]
    }
  },
  {
    "id": "C90",
    "code": "C90",
    "name": "高仿制式配枪模型",
    "pack": "base",
    "memoryQuote": "结构与分量都和真家伙分毫不差，只要没人敢赌那一枪的真假，一步之内众生平等。",
    "type": "red",
    "cost": 20,
    "tags": [
      "item",
      "freedom",
      "event"
    ],
    "immediateEffect": {
      "advanceAuthority": 1,
      "lightMapNodes": 1
    }
  }
]

export const CARD_MAP: Record<string, CardDef> = Object.fromEntries(
  CARDS.map((c) => [c.id, c])
)

export const ROLE_MAP: Record<string, RoleDef> = Object.fromEntries(
  ROLES.map((r) => [r.id, r])
)

export const TALENT_MAP: Record<string, TalentDef> = Object.fromEntries(
  TALENTS.map((t) => [t.id, t])
)
