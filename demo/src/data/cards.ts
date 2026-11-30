import { CardDef, RoleDef, TalentDef } from '../types/game'

export type MemoryPackGroup = 'season1' | 'expansion'

export interface MemoryChapterMeta {
  key: string
  index: number
  title: string
  group: MemoryPackGroup
}

export const MEMORY_CHAPTERS: MemoryChapterMeta[] = [
  {
    "key": "Episode-01",
    "index": 1,
    "title": "第一幕 · 苍白有瑕的囚笼",
    "group": "season1"
  },
  {
    "key": "Episode-02",
    "index": 2,
    "title": "第二幕 · 铁锈晕染的喜欢",
    "group": "season1"
  },
  {
    "key": "Episode-03",
    "index": 3,
    "title": "第三幕 · 二者难兼的希望",
    "group": "season1"
  },
  {
    "key": "Episode-04",
    "index": 4,
    "title": "第四幕 · 无选择的糖",
    "group": "season1"
  },
  {
    "key": "Episode-05",
    "index": 5,
    "title": "第五幕 · 墨色晕染的白纸",
    "group": "season1"
  },
  {
    "key": "Episode-06",
    "index": 6,
    "title": "第六幕 · 光与暗的界限",
    "group": "season1"
  },
  {
    "key": "S2-穹窿",
    "index": 7,
    "title": "第二卷 · 穹窿",
    "group": "expansion"
  },
  {
    "key": "OLD-忘川",
    "index": 8,
    "title": "旧卷 · 何以渡忘川",
    "group": "expansion"
  },
  {
    "key": "EX-番外",
    "index": 9,
    "title": "番外集",
    "group": "expansion"
  },
  {
    "key": "DRAFT-旧稿",
    "index": 10,
    "title": "早期旧稿",
    "group": "expansion"
  }
]

// 角色表：R01～R06 为第一卷核心角色，R07～R08 为补齐双人 4×2 轮抽的原著登场角色
export const ROLES: RoleDef[] = [
  {
    "id": "R01",
    "code": "R01",
    "name": "51号 · 单小林",
    "isCoreTestRole": true,
    "startingStamina": 35,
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
    "quote": "我的笔墨落在纸上，总是一片空白，不论写下多少笔画，都构不成字迹。"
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
    "quote": "因为心灵与心灵之间，是不一样的。"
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
    "quote": "生在这里，长在这里，逃出去，去哪里。"
  },
  {
    "id": "R04",
    "code": "R04",
    "name": "前代实验体 · 珂珂",
    "isCoreTestRole": true,
    "startingStamina": 45,
    "startingSanity": 75,
    "startingAttributes": {
      "compute": 2,
      "physique": -1
    },
    "startingResources": {
      "psy": 2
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
    "quote": "我在屏幕里和书本上看过一些，但是，亲自出去的话，一定有很多很多不一样。"
  },
  {
    "id": "R05",
    "code": "R05",
    "name": "17号 · 诗琪",
    "isCoreTestRole": true,
    "startingStamina": 48,
    "startingSanity": 65,
    "startingResources": {
      "trust": 2
    },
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
    "quote": "此即为我们的应许之地，十七……还有两个小家伙。踏出这一步，我们就得到安宁了。"
  },
  {
    "id": "R06",
    "code": "R06",
    "name": "小丑面具",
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
    "quote": "我、不、想、再、这、样、下、去、了。"
  },
  {
    "id": "R07",
    "code": "R07",
    "name": "异乡少女 · 婕娜",
    "startingStamina": 43,
    "startingSanity": 78,
    "startingAttributes": {
      "perception": 1
    },
    "tags": [
      "outside"
    ],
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
            "sanity": 3
          }
        }
      ]
    },
    "quote": "坐过站了吗？没关系没关系，本小姐今天，坐到哪里是哪里！"
  },
  {
    "id": "R08",
    "code": "R08",
    "name": "独行玩家 · 秋秋",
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
    "quote": "小小的剪影不复方才的正襟危坐，轻松而自由地，消失在麦浪翻涌的镀金原野。"
  }
]

// 天赋表：T01～T14 共 14 张正式天赋
export const TALENTS: TalentDef[] = [
  {
    "id": "T01",
    "code": "T01",
    "name": "自愈体质",
    "tags": [],
    "effect": {
      "attributes": {
        "physique": 3
      },
      "resourcesGain": {
        "stamina": 8
      }
    },
    "quote": "不用啦，放着不管，自己就好了。"
  },
  {
    "id": "T02",
    "code": "T02",
    "name": "心灵光晕",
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
    "quote": "那团光晕在跟我说话：“感觉到了吗？我的隔壁还有人！有一个别人的心灵！”"
  },
  {
    "id": "T03",
    "code": "T03",
    "name": "讨巧搭话",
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
    "quote": "护士告诉我：“我很喜欢和人说话，但我不擅长说话，所以我需要学习。”"
  },
  {
    "id": "T04",
    "code": "T04",
    "name": "看守空当",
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
    "quote": "手推车的轮子骨碌骨碌滚动。"
  },
  {
    "id": "T05",
    "code": "T05",
    "name": "敏锐听觉",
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
    "quote": "声波也是波，也有办法解析，所以能力者的听力比你们要好一些。"
  },
  {
    "id": "T06",
    "code": "T06",
    "name": "暗留后手",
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
    "quote": "最重要的不是推演和计算，而是想象力，哪怕只有0.01%的成功率，都是珍贵的方案。"
  },
  {
    "id": "T07",
    "code": "T07",
    "name": "渐醒旧梦",
    "tags": [
      "truth"
    ],
    "effect": {
      "resourcesGain": {
        "stamina": 8
      },
      "drawCards": 3
    },
    "quote": "和护士说的一样，那次手术之后，我的头脑里偶尔会闪回一些零零碎碎的记忆片段。"
  },
  {
    "id": "T08",
    "code": "T08",
    "name": "记忆碎叶",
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
    "quote": "回忆自动被大脑切断，却一定漏掉了什么重要的东西。"
  },
  {
    "id": "T09",
    "code": "T09",
    "name": "隔墙敲击",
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
    "quote": "隔壁，拍打墙壁的声音猛烈地响起。"
  },
  {
    "id": "T10",
    "code": "T10",
    "name": "乖巧配合",
    "tags": [],
    "effect": {
      "expValue": 2,
      "bondLose": 15,
      "resourcesGain": {
        "stamina": 6
      }
    },
    "quote": "“明白，我会好好配合。”"
  },
  {
    "id": "T11",
    "code": "T11",
    "name": "特殊关照",
    "tags": [
      "trust"
    ],
    "effect": {
      "resourcesGain": {
        "stamina": 6
      },
      "freeRelationCategory": "person_except_ye"
    },
    "quote": "“主人是个好人，你放心吧，他很喜欢你们这些实验体。”"
  },
  {
    "id": "T12",
    "code": "T12",
    "name": "荒芜花园",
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
    "quote": "“到底有多久没人打理了啊，这个地方。”"
  },
  {
    "id": "T13",
    "code": "T13",
    "name": "内环许可",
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
    "quote": "“接下来是一些比较常规的测试，其实在房间里也可以完成，但主人希望做个展示。”"
  },
  {
    "id": "T14",
    "code": "T14",
    "name": "熟悉走廊",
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
    "quote": "金属门缓缓裂开，熟悉的走廊映入眼帘。"
  }
]

// 单卡表：C01～C148 共 148 张模块化卡池（60 张通用基础包 + 48 张第一卷前六幕记忆包 + 40 张四套外传旧稿扩展包）
export const CARDS: CardDef[] = [
  {
    "id": "C01",
    "code": "C01",
    "name": "感应头盔",
    "pack": "base",
    "memoryQuote": "护士给我戴上一个头盔，头盔上拖着一根数据线，连接到房间里的计算机设备。",
    "type": "blue",
    "cost": 10,
    "tags": [
      "psy",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 5
    },
    "passive": {
      "psyRateBonus": 1
    }
  },
  {
    "id": "C02",
    "code": "C02",
    "name": "观察室",
    "pack": "base",
    "type": "blue",
    "cost": 15,
    "tags": [
      "psy",
      "place"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "resourcesGain": {
        "psy": 2
      }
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
    "name": "八音盒",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "她忽然发现，八音盒里，从未发出任何声音。",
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
    "name": "限时解题",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "倒计时还剩下600秒左右时，难度陡然攀升，给了我一些压力。",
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
    "name": "读唇语",
    "pack": "base",
    "type": "blue",
    "cost": 8,
    "tags": [
      "psy",
      "truth"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "resourcesGain": {
        "psy": 1
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "psy": 2
      },
      "resourcesGain": {
        "clue": 1
      },
      "drawCards": 1
    }
  },
  {
    "id": "C06",
    "code": "C06",
    "name": "夜半赌约",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "双手枕在脑后，我说：“赌一把吧，为了你的钱。刘岚，你能搞定玛茵之脑的事，我就没问题。”",
    "type": "blue",
    "cost": 13,
    "tags": [
      "psy",
      "truth"
    ],
    "requirements": {
      "minTruth": 4
    },
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 1
      }
    },
    "blueAction": {
      "sanitySpend": 5,
      "resourcesGain": {
        "psy": 2
      },
      "drawCards": 1
    }
  },
  {
    "id": "C07",
    "code": "C07",
    "name": "寻找双亲",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "“这孩子找不到爸爸妈妈，所以陷入焦躁和恐惧，想要处理情绪，必须解决问题产生的根因。”",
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
      "sanityGain": 3,
      "attributes": {
        "compute": 1,
        "perception": 1
      }
    }
  },
  {
    "id": "C08",
    "code": "C08",
    "name": "打翻头盔",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "在冰凉的地板上，躺着医生头部佩戴的屏蔽仪器。",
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
    "name": "礼貌问好",
    "pack": "base",
    "memoryQuote": "我和她混熟了一些之后，说话也不像刚开始那么拘谨。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "trust",
      "freedom"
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
    "name": "复古钢笔",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "“不过，议员先生的耐心有限，光靠纸面上的玩具是融不到钱的，他希望看到能落地的应用。”",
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
    "name": "白大褂",
    "pack": "base",
    "memoryQuote": "紧跟着的是穿着白袍的实验人员。",
    "type": "green",
    "cost": 12,
    "tags": [
      "trust",
      "item"
    ],
    "immediateEffect": {
      "advanceAuthority": 1,
      "resourcesGain": {
        "opp": 1,
        "stamina": 1
      }
    }
  },
  {
    "id": "C12",
    "code": "C12",
    "name": "递纸条",
    "pack": "base",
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
    "name": "熟面孔",
    "pack": "base",
    "memoryQuote": "护士忙完她的事情之后，回来陪我聊天，姑且打发时间。",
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
    "name": "撞落文件",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "刘岚蹲下来收拾摔落一地的平板和文件。",
    "type": "green",
    "cost": 12,
    "tags": [
      "clue",
      "scheme"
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
    "name": "查房",
    "pack": "base",
    "type": "red",
    "cost": 9,
    "tags": [
      "clue",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 3
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C16",
    "code": "C16",
    "name": "深呼吸",
    "pack": "base",
    "type": "green",
    "cost": 7,
    "tags": [
      "sanity",
      "scheme"
    ],
    "immediateEffect": {
      "sanityGain": 12,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C17",
    "code": "C17",
    "name": "走廊草图",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "走廊是一段圆弧，两端都有甬道。",
    "type": "green",
    "cost": 9,
    "tags": [
      "clue",
      "freedom"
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
    "name": "观察窗",
    "pack": "base",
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
    "name": "翻抽屉",
    "pack": "base",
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
        "clue": 3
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
    "name": "值班表",
    "pack": "base",
    "type": "blue",
    "cost": 6,
    "tags": [
      "clue",
      "scheme"
    ],
    "immediateEffect": {
      "sanityGain": 2,
      "resourcesGain": {
        "clue": 1
      }
    },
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
    "name": "偷藏餐叉",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "回收餐盘的时候，她弯下腰，从床底下的缝隙里摸出一把叉子。",
    "type": "green",
    "cost": 6,
    "tags": [
      "scheme",
      "item"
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
    "name": "撬锁",
    "pack": "base",
    "type": "green",
    "cost": 9,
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
    "name": "配电箱",
    "pack": "base",
    "type": "blue",
    "cost": 10,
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
    "name": "张嘴查药",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "她注视着我把药片吞了下去，然后让我张开嘴巴，确保药片没有被藏在舌头下方或是别的地方，而后偷偷吐掉。",
    "type": "green",
    "cost": 5,
    "tags": [
      "freedom",
      "scheme"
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
    "name": "甬道",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "甬道就像一个电梯间，只不过电梯是上下移动，而它兼具了水平移动。",
    "type": "green",
    "cost": 6,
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
        "clue": 1
      }
    }
  },
  {
    "id": "C26",
    "code": "C26",
    "name": "查房间隙",
    "pack": "base",
    "type": "blue",
    "cost": 10,
    "tags": [
      "freedom",
      "scheme"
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
    "name": "加餐",
    "pack": "base",
    "type": "green",
    "cost": 9,
    "tags": [
      "item",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 2
      },
      "resourcesGain": {
        "stamina": 2
      }
    }
  },
  {
    "id": "C28",
    "code": "C28",
    "name": "潜意识",
    "pack": "base",
    "type": "green",
    "cost": 11,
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
    "name": "心理暗示",
    "pack": "base",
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
      "advanceAuthority": 1,
      "resourcesGain": {
        "trust": 1,
        "stamina": 1
      }
    }
  },
  {
    "id": "C30",
    "code": "C30",
    "name": "海平面",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "海平面下的鱼，轻轻搭上我的触须。",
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
      "bondGain": 15
    },
    "passive": {
      "nightHighSanityBonus": {
        "minSanity": 80,
        "staminaGain": 2,
        "bondGain": 5
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C31",
    "code": "C31",
    "name": "强行回忆",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我将心景幻成之利刃，刺向自己的心灵。",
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
    "name": "水箱",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "细发被拽住，仰头的姿势遭遇巨力阻碍，死死地按下去。",
    "type": "red",
    "cost": 6,
    "tags": [
      "psy",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "psy": 2,
        "hazard": 3
      }
    }
  },
  {
    "id": "C33",
    "code": "C33",
    "name": "分担痛楚",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "“痛楚这种东西，一人分一半承担，就会没有那么难以忍受。”",
    "type": "red",
    "cost": 7,
    "tags": [
      "psy",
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
        "psy": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C34",
    "code": "C34",
    "name": "电击鞭",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "“打完了吗？”我哑着嗓子问。",
    "type": "red",
    "cost": 11,
    "tags": [
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "advanceChaos": 1,
      "resourcesGain": {
        "opp": 1,
        "hazard": 1
      }
    }
  },
  {
    "id": "C35",
    "code": "C35",
    "name": "银色徽章",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "她的胸口佩戴着一个徽章，图案像棵倒垂的树，枝桠两边分岔。",
    "type": "green",
    "cost": 5,
    "tags": [
      "truth",
      "clue"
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
    "name": "记事本",
    "pack": "base",
    "type": "blue",
    "cost": 10,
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
    "tokenName": "笔记"
  },
  {
    "id": "C37",
    "code": "C37",
    "name": "试探提问",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "对于我的提问，护士一般都会快速给出答案，或者快速拒绝回答。",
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
    "name": "双层圆环",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我再次确认E2区的结构——一个双层嵌套的圆环，外层一圈普通病房，中间一圈特护病房、办公区域，中厅和数据中心等研究设施包裹在内层。",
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
    "name": "训练数据",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "“我的脑波被拿去当训练数据，足够多时你们用来解析心感力场。所以我越努力工作，就让自己越容易被淘汰掉？”",
    "type": "green",
    "cost": 18,
    "tags": [
      "truth",
      "scheme"
    ],
    "requirements": {
      "minTruth": 5
    },
    "immediateEffect": {
      "attributes": {
        "compute": 1,
        "scheme": 1
      },
      "drawCards": 2
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C40",
    "code": "C40",
    "name": "条件反射",
    "pack": "base",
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
    "name": "家属探视",
    "pack": "base",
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
        "physique": 1,
        "charm": 1
      },
      "advanceAuthority": 1
    }
  },
  {
    "id": "C42",
    "code": "C42",
    "name": "备用钥匙",
    "pack": "base",
    "type": "blue",
    "cost": 16,
    "tags": [
      "truth",
      "item"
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
    "name": "封存档案",
    "pack": "base",
    "memoryQuote": "“开玩笑的，我们往里走吧，去弄明白你想知道的、全部的真相。”",
    "type": "green",
    "cost": 22,
    "tags": [
      "truth",
      "sanity"
    ],
    "requirements": {
      "minTruth": 7
    },
    "immediateEffect": {
      "expValue": 2,
      "drawCards": 2
    },
    "vp": {
      "fixed": 3
    }
  },
  {
    "id": "C44",
    "code": "C44",
    "name": "装不认识",
    "pack": "base",
    "memoryQuote": "“我不认识她，你最好还是换个东西威胁我。”",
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
    "name": "橘子糖",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我沉默抿着水果糖，打量墙那头的女生，思绪复杂。",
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
    "name": "透明房间",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "六面透明的房间里，她箕坐于地，墙面的透明度渐渐消失，变回纯洁无瑕的白。",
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
    "memoryQuote": "“可以叫我一声妹妹吗？”",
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
    "name": "贴墙夜谈",
    "pack": "base",
    "memoryQuote": "她睡不着，于是找我聊天。",
    "type": "blue",
    "cost": 6,
    "tags": [
      "bond",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 4,
      "bondGain": 10
    },
    "blueAction": {
      "sanityGain": 4,
      "bondGain": 8,
      "resourcesSpend": {
        "opp": 1
      }
    }
  },
  {
    "id": "C49",
    "code": "C49",
    "name": "各自隐瞒",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "隐瞒了一部分方案的，不止她一个人。",
    "type": "red",
    "cost": 18,
    "tags": [
      "trust",
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "expValue": 1,
      "bondGain": 20,
      "resourcesGain": {
        "opp": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C50",
    "code": "C50",
    "name": "心灵感应",
    "pack": "base",
    "memoryQuote": "“嘘——别出声！用心灵来说话！”",
    "type": "blue",
    "cost": 20,
    "tags": [
      "bond",
      "psy"
    ],
    "immediateEffect": {
      "bondGain": 5,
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
    "name": "冲向阳光",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "指缝间漏下金黄，那是久违的阳光啊。",
    "type": "blue",
    "cost": 25,
    "tags": [
      "bond",
      "outside"
    ],
    "immediateEffect": {
      "bondGain": 12,
      "sanityGain": 8
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "bondGain": 10,
      "sanityGain": 4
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
    "name": "回家",
    "pack": "base",
    "memoryQuote": "“我要回家……呜……我们回家。”",
    "type": "green",
    "cost": 24,
    "tags": [
      "bond",
      "trust"
    ],
    "requirements": {
      "minTag": {
        "tag": "bond",
        "count": 2
      }
    },
    "immediateEffect": {
      "sanityGain": 10,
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
    "name": "白色药片",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "“吃这个，温开水送服，有助于恢复记忆。”",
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
      "sanityGain": 9,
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
    "name": "调光笔",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "白色的笔尖在墙上接触到哪里，哪里就发光，黑色的则是熄灭。",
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
    "name": "既视感",
    "pack": "base",
    "type": "green",
    "cost": 14,
    "tags": [
      "truth",
      "place"
    ],
    "requirements": {
      "maxChaos": 5
    },
    "immediateEffect": {
      "lightMapNodes": 1,
      "salvageFromDiscard": 3
    }
  },
  {
    "id": "C56",
    "code": "C56",
    "name": "充气城堡",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "堆满海洋球的充气城堡，结构复杂的立体迷宫滑梯，上下攀爬的网，水上悠波球对对碰……哇，好想玩。",
    "type": "blue",
    "cost": 11,
    "tags": [
      "outside",
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 4
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "sanityGain": 10
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C57",
    "code": "C57",
    "name": "监控死角",
    "pack": "base",
    "memoryQuote": "所以我们决定躲开所有人。",
    "type": "blue",
    "cost": 13,
    "tags": [
      "place",
      "clue"
    ],
    "immediateEffect": {
      "sanityGain": 4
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
    "name": "清洁舱",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "泡沫漫涌，褪去，一遍又一遍。",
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
    "name": "汉堡",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "“好想吃一个汉堡啊。”",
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
        "stamina": 2
      },
      "addAnyItemTokens": 1
    }
  },
  {
    "id": "C60",
    "code": "C60",
    "name": "应激反应",
    "pack": "base",
    "type": "red",
    "cost": 3,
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
        "stamina": 4
      },
      "drawCards": 2
    }
  },
  {
    "id": "C61",
    "code": "C61",
    "name": "脑电图",
    "pack": "base",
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
        "stamina": 1
      }
    }
  },
  {
    "id": "C62",
    "code": "C62",
    "name": "密码锁",
    "pack": "base",
    "memoryQuote": "“没关系，会有办法打开的。”",
    "type": "green",
    "cost": 8,
    "tags": [
      "truth",
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "resourcesGain": {
        "clue": 1
      }
    }
  },
  {
    "id": "C63",
    "code": "C63",
    "name": "急诊警报",
    "pack": "base",
    "memoryQuote": "什么东西破碎的声音传来，接着是刺耳的警报声。",
    "type": "red",
    "cost": 12,
    "tags": [
      "psy",
      "event"
    ],
    "requirements": {
      "minTag": {
        "tag": "psy",
        "count": 2
      }
    },
    "immediateEffect": {
      "advanceChaos": 1,
      "drawCards": 1
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C64",
    "code": "C64",
    "name": "套近乎",
    "pack": "base",
    "type": "green",
    "cost": 12,
    "tags": [
      "trust",
      "place"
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
    "name": "吊桥效应",
    "pack": "base",
    "type": "red",
    "cost": 9,
    "tags": [
      "bond",
      "event"
    ],
    "requirements": {
      "minChaos": 3
    },
    "immediateEffect": {
      "expValue": 1,
      "bondGain": 20,
      "resourcesGain": {
        "opp": 1
      }
    }
  },
  {
    "id": "C66",
    "code": "C66",
    "name": "消防演习",
    "pack": "base",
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
    "name": "掌纹门",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "护士的手掌印上去，墙面便左右分开，待她通过后，自动合上。",
    "type": "green",
    "cost": 8,
    "tags": [
      "clue",
      "place"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 4
      }
    }
  },
  {
    "id": "C68",
    "code": "C68",
    "name": "听脚步",
    "pack": "base",
    "memoryQuote": "房间外，脚步声由远及近，又由近及远。",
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
    "name": "空病房",
    "pack": "base",
    "memoryQuote": "里面已不再有活生生的心灵。",
    "type": "green",
    "cost": 11,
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
    "name": "通风管",
    "pack": "base",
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
    "name": "记路线",
    "pack": "base",
    "type": "green",
    "cost": 11,
    "tags": [
      "scheme",
      "clue"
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
    "name": "装病",
    "pack": "base",
    "memoryQuote": "“护士姐姐，我主要是头疼，可以给我一些止痛药吗？”",
    "type": "red",
    "cost": 6,
    "tags": [
      "psy",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "resourcesGain": {
        "trust": 3,
        "hazard": 4
      }
    }
  },
  {
    "id": "C73",
    "code": "C73",
    "name": "安慰剂",
    "pack": "base",
    "type": "red",
    "cost": 6,
    "tags": [
      "outside",
      "event"
    ],
    "immediateEffect": {
      "sanityGain": 15,
      "resourcesGain": {
        "stamina": 1
      },
      "addAnyItemTokens": 1
    }
  },
  {
    "id": "C74",
    "code": "C74",
    "name": "熄灯停电",
    "pack": "base",
    "memoryQuote": "到了十点整，四面墙壁和天花板发出的白光准时熄灭。",
    "type": "red",
    "cost": 15,
    "tags": [
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "advanceChaos": 2
    }
  },
  {
    "id": "C75",
    "code": "C75",
    "name": "制造骚乱",
    "pack": "base",
    "type": "red",
    "cost": 8,
    "tags": [
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 2,
        "opp": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C76",
    "code": "C76",
    "name": "热牛奶",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "“喝吧，助眠的，要加糖我这里有。”",
    "type": "green",
    "cost": 6,
    "tags": [
      "sanity",
      "item"
    ],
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
    "name": "幽闭恐惧",
    "pack": "base",
    "type": "red",
    "cost": 4,
    "tags": [
      "psy",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "advanceChaos": 1,
      "resourcesGain": {
        "psy": 2
      }
    }
  },
  {
    "id": "C78",
    "code": "C78",
    "name": "值班电脑",
    "pack": "base",
    "type": "green",
    "cost": 9,
    "tags": [
      "psy",
      "place"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "drawCards": 1
    }
  },
  {
    "id": "C79",
    "code": "C79",
    "name": "道谢",
    "pack": "base",
    "memoryQuote": "“谢谢你。”护士傻傻地说。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "bond"
    ],
    "immediateEffect": {
      "bondGain": 6,
      "attributes": {
        "charm": 1
      }
    }
  },
  {
    "id": "C80",
    "code": "C80",
    "name": "装睡",
    "pack": "base",
    "type": "green",
    "cost": 5,
    "tags": [
      "freedom",
      "scheme"
    ],
    "requirements": {
      "maxChaos": 4
    },
    "immediateEffect": {
      "sanityGain": 5,
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C81",
    "code": "C81",
    "name": "放风",
    "pack": "base",
    "memoryQuote": "初夏的风，呼啦啦的吹起来。",
    "type": "green",
    "cost": 6,
    "tags": [
      "freedom",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C82",
    "code": "C82",
    "name": "按时服药",
    "pack": "base",
    "memoryQuote": "护士说得没错，失忆的恢复再急也没有用，只能慢慢来。",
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
    "name": "对暗号",
    "pack": "base",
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
      "sanityGain": 10,
      "bondGain": 15,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C84",
    "code": "C84",
    "name": "玉米粥",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "粥里面加了玉米粒，我很喜欢。",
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
    "name": "例行体检",
    "pack": "base",
    "type": "green",
    "cost": 4,
    "tags": [
      "place",
      "clue"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1
      },
      "resourcesGain": {
        "stamina": 2
      }
    }
  },
  {
    "id": "C86",
    "code": "C86",
    "name": "做白日梦",
    "pack": "base",
    "type": "blue",
    "cost": 12,
    "tags": [
      "outside",
      "place"
    ],
    "immediateEffect": {
      "sanityGain": 8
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
            "sanity": 3
          }
        }
      ]
    }
  },
  {
    "id": "C87",
    "code": "C87",
    "name": "镇静剂",
    "pack": "base",
    "type": "blue",
    "cost": 10,
    "tags": [
      "psy",
      "item"
    ],
    "immediateEffect": {
      "addSelfTokens": 2
    },
    "blueAction": {
      "resourcesGain": {
        "psy": 2
      },
      "spendSelfTokens": 1
    },
    "passive": {
      "addSelfTokenOnVisitPanels": {
        "panelIds": [
          "kishimoto",
          "nurse"
        ],
        "amount": 1
      }
    },
    "hasItemTokens": true,
    "tokenName": "剂量"
  },
  {
    "id": "C88",
    "code": "C88",
    "name": "顺手牵羊",
    "pack": "base",
    "type": "red",
    "cost": 5,
    "tags": [
      "item",
      "event"
    ],
    "immediateEffect": {
      "sanityGain": 2,
      "resourcesGain": {
        "stamina": 2,
        "hazard": 2
      },
      "addAnyItemTokens": 1
    }
  },
  {
    "id": "C89",
    "code": "C89",
    "name": "储物柜",
    "pack": "base",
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
    "name": "门禁卡",
    "pack": "base",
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
  },
  {
    "id": "C91",
    "code": "C91",
    "name": "迷药毛巾",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "护士把手里的毛巾往我脸上捂，我变得晕乎乎的，就要失去意识。",
    "type": "red",
    "cost": 7,
    "tags": [
      "sanity",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "advanceAuthority": 1,
      "resourcesGain": {
        "clue": 2
      }
    }
  },
  {
    "id": "C92",
    "code": "C92",
    "name": "精准报时",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "护士一股脑说了出来，像精准报时的闹钟。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "clue"
    ],
    "immediateEffect": {
      "sanityGain": 3,
      "resourcesGain": {
        "trust": 2,
        "clue": 2
      }
    }
  },
  {
    "id": "C93",
    "code": "C93",
    "name": "童年灰兔",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "“你知道吗，失去了会伤心的感觉，就叫喜欢。”",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "truth"
    ],
    "immediateEffect": {
      "attributes": {
        "charm": 1
      }
    }
  },
  {
    "id": "C94",
    "code": "C94",
    "name": "午夜惨叫",
    "pack": "memory",
    "storyEpisode": "Episode-02",
    "chapterIndex": 2,
    "memoryQuote": "深夜，嘶哑的惨叫声从走廊里传来。",
    "type": "red",
    "cost": 16,
    "tags": [
      "sanity",
      "event"
    ],
    "requirements": {
      "minSanity": 15
    },
    "immediateEffect": {
      "sanitySpend": 15,
      "advanceChaos": 2,
      "resourcesGain": {
        "clue": 2
      }
    }
  },
  {
    "id": "C95",
    "code": "C95",
    "name": "隔壁星光",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "在黑暗中，眼前变得星光点点，有一团模糊的光晕。",
    "type": "blue",
    "cost": 8,
    "tags": [
      "psy",
      "bond"
    ],
    "immediateEffect": {
      "bondGain": 5
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "resourcesGain": {
        "psy": 2
      },
      "bondGain": 5
    }
  },
  {
    "id": "C96",
    "code": "C96",
    "name": "病历夹",
    "pack": "base",
    "type": "green",
    "cost": 13,
    "tags": [
      "truth",
      "clue"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "attributes": {
        "perception": 1
      },
      "drawCards": 2
    }
  },
  {
    "id": "C97",
    "code": "C97",
    "name": "苏醒呼唤",
    "pack": "memory",
    "storyEpisode": "Episode-01",
    "chapterIndex": 1,
    "memoryQuote": "“都过去一整天了！担心死我了！”",
    "type": "blue",
    "cost": 16,
    "tags": [
      "bond",
      "place"
    ],
    "requirements": {
      "minBond": 40
    },
    "immediateEffect": {
      "bondGain": 10,
      "sanityGain": 5
    },
    "passive": {
      "tagDiscounts": {
        "bond": 2
      },
      "onPlayTagTriggers": [
        {
          "tags": [
            "bond"
          ],
          "includeSelf": false,
          "reward": {
            "sanity": 5
          }
        }
      ]
    }
  },
  {
    "id": "C98",
    "code": "C98",
    "name": "单轨车",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "印象里，与生俱来地，她的周围就已环绕着永不止息的单轨车，将天边云翳映成浅紫红色的都市霓虹。",
    "type": "green",
    "cost": 9,
    "tags": [
      "truth",
      "outside"
    ],
    "immediateEffect": {
      "sanityGain": 5,
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C99",
    "code": "C99",
    "name": "加长跑车",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "中央空调的冷风混着香水气息从摇下的车窗吹进来，窗里窗外，仿佛两个世界。",
    "type": "blue",
    "cost": 18,
    "tags": [
      "trust",
      "outside"
    ],
    "requirements": {
      "minAuthority": 3
    },
    "immediateEffect": {
      "extraAutonomyLimit": 1,
      "attributes": {
        "freedom": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C100",
    "code": "C100",
    "name": "单向玻璃",
    "pack": "memory",
    "storyEpisode": "Episode-03",
    "chapterIndex": 3,
    "memoryQuote": "上方的单向玻璃突然变得透明，医生向护士示意：“就到这里吧。”",
    "type": "blue",
    "cost": 14,
    "tags": [
      "truth",
      "place"
    ],
    "requirements": {
      "minTruth": 4
    },
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "drawCards": 1,
      "sanityGain": 4
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C101",
    "code": "C101",
    "name": "柔软白墙",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "原本坚硬的材质渐渐凹下去，我用全身力气撞上去，墙面竟变得如此柔软，陷出一个流形的坑将我包裹、承接，然后缓缓弹回。",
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
    "id": "C102",
    "code": "C102",
    "name": "逗弄白兔",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "隔着变为透明的墙面，我与一只白兔面面相觑。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "freedom",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 5
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "resourcesGain": {
        "psy": 2
      },
      "sanityGain": 3
    }
  },
  {
    "id": "C103",
    "code": "C103",
    "name": "玛茵之脑",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "中厅地板下陷，升起一座直径约两米的大型容器，其中浸泡着奇异的生物组织，有丰富的褶皱，贴满电极，通过一定规律编排在一起。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "place",
      "clue"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "attributes": {
        "compute": 1
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "resourcesGain": {
        "psy": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C104",
    "code": "C104",
    "name": "私下交易",
    "pack": "memory",
    "storyEpisode": "Episode-04",
    "chapterIndex": 4,
    "memoryQuote": "我们都知道彼此在打什么算盘。总得给我点希望，不是吗？",
    "type": "blue",
    "cost": 18,
    "tags": [
      "trust",
      "scheme"
    ],
    "immediateEffect": {
      "attributes": {
        "scheme": 1
      },
      "resourcesGain": {
        "opp": 1
      }
    },
    "passive": {
      "tagDiscounts": {
        "scheme": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C105",
    "code": "C105",
    "name": "满地糖果",
    "pack": "memory",
    "storyEpisode": "Episode-05",
    "chapterIndex": 5,
    "memoryQuote": "刘岚离开又折返，将兜里所有的糖哗啦啦往下丢。",
    "type": "green",
    "cost": 5,
    "tags": [
      "item",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 8,
      "resourcesGain": {
        "trust": 1,
        "stamina": 2
      }
    }
  },
  {
    "id": "C106",
    "code": "C106",
    "name": "十字路口",
    "pack": "memory",
    "storyEpisode": "Episode-06",
    "chapterIndex": 6,
    "memoryQuote": "十字路口的瘤无形消融，跑车缓缓驶过，从远而近，像烧红的铁球坠入冰块，杨代轻轻鼓掌。",
    "type": "red",
    "cost": 11,
    "tags": [
      "outside",
      "event"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "expValue": 1,
      "sanityGain": 8,
      "drawCards": 1
    }
  },
  {
    "id": "C107",
    "code": "C107",
    "name": "换班",
    "pack": "base",
    "type": "green",
    "cost": 9,
    "tags": [
      "freedom",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      },
      "resourcesGain": {
        "opp": 1,
        "stamina": 1
      }
    }
  },
  {
    "id": "C108",
    "code": "C108",
    "name": "偷听",
    "pack": "base",
    "memoryQuote": "他们以为自己说得很小声，其实想要听见并不难。",
    "type": "green",
    "cost": 8,
    "tags": [
      "clue",
      "truth"
    ],
    "immediateEffect": {
      "attributes": {
        "perception": 1
      }
    }
  },
  {
    "id": "C109",
    "code": "C109",
    "name": "未干字迹",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "未干的字迹，被手掌擦得模糊。她的字很秀气，容易辨认，方便阅读。",
    "type": "green",
    "cost": 5,
    "tags": [
      "truth",
      "clue"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      },
      "sanityGain": 3
    }
  },
  {
    "id": "C110",
    "code": "C110",
    "name": "烤硬币",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "单小伊关掉燃气灶，蓝色的火焰熄灭，在灶台中央的圆柱上，露出被烤得黑漆漆的可怜硬币。",
    "type": "green",
    "cost": 6,
    "tags": [
      "scheme",
      "item"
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
    "id": "C111",
    "code": "C111",
    "name": "蓝风铃草",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "风儿轻轻吹过，奏响了永昼草原喧嚣不止的蓝风铃。",
    "type": "green",
    "cost": 8,
    "tags": [
      "psy",
      "bond"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "sanityGain": 4,
      "bondGain": 10
    }
  },
  {
    "id": "C112",
    "code": "C112",
    "name": "喂白鸽",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "单小伊蹑手蹑脚，缓慢低下身，跪在木板桥拱起的路面上，那鸽子便不再逃跑，啄食着她平摊掌心展示着的面包渣和谷粒……",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "sanity"
    ],
    "immediateEffect": {
      "attributes": {
        "charm": 1
      },
      "sanityGain": 3
    }
  },
  {
    "id": "C113",
    "code": "C113",
    "name": "传送信标",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "小伊依言，将自己的信标仔细钉在树干的空洞中。",
    "type": "green",
    "cost": 12,
    "tags": [
      "place",
      "freedom"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "lightMapNodes": 1,
      "resourcesGain": {
        "opp": 1
      }
    }
  },
  {
    "id": "C114",
    "code": "C114",
    "name": "火堆夜话",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "火堆边的夜，众人聊起天来，讲述着穹窿里，或穹窿外的故事。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "trust",
      "bond"
    ],
    "immediateEffect": {
      "bondGain": 10,
      "sanityGain": 5
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "sanityGain": 6,
      "bondGain": 10
    }
  },
  {
    "id": "C115",
    "code": "C115",
    "name": "珠联璧",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "当阴鱼和阳鱼的距离由远及近时，原本晦暗的玉会越来越亮，温度也会变暖、变烫。",
    "type": "blue",
    "cost": 14,
    "tags": [
      "psy",
      "item"
    ],
    "immediateEffect": {
      "bondGain": 10,
      "resourcesGain": {
        "psy": 1
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "psy": 1
      },
      "resourcesGain": {
        "clue": 1
      },
      "bondGain": 5
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C116",
    "code": "C116",
    "name": "黑色方碑",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "只见教堂中央，矗立着一座黑色方碑。",
    "type": "blue",
    "cost": 16,
    "tags": [
      "truth",
      "place"
    ],
    "requirements": {
      "minTruth": 5
    },
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      }
    },
    "blueAction": {
      "resourcesSpend": {
        "clue": 1
      },
      "drawCards": 1,
      "sanityGain": 4
    },
    "vp": {
      "fixed": 2
    }
  },
  {
    "id": "C117",
    "code": "C117",
    "name": "宝箱怪",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "伪装成宝箱的拟态生物，愚弄冒险者是刻在基因里的本能。",
    "type": "red",
    "cost": 8,
    "tags": [
      "scheme",
      "item",
      "event"
    ],
    "immediateEffect": {
      "resourcesGain": {
        "hazard": 3,
        "opp": 1
      },
      "drawCards": 1
    }
  },
  {
    "id": "C118",
    "code": "C118",
    "name": "扣铁锅",
    "pack": "memory",
    "storyEpisode": "S2-穹窿",
    "chapterIndex": 7,
    "memoryQuote": "我抓住机会，将一口巨大的铁锅扣在单小伊头顶，她的整个上半身被罩在锅里，两条腿露在外面蹬啊蹬，我顺手抄起一柄擀面杖，对准铁锅底部的中心。",
    "type": "red",
    "cost": 16,
    "tags": [
      "freedom",
      "event"
    ],
    "requirements": {
      "minChaos": 3
    },
    "immediateEffect": {
      "advanceChaos": 1,
      "resourcesGain": {
        "opp": 2,
        "stamina": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C119",
    "code": "C119",
    "name": "针筒笔",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "小喵忐忑地把它拔出来，一只手堪堪握住，推了一下针筒尾部发现居然是一支笔，我们俩笑个不停，小伊跑过来疑惑地问：“怎么了？”",
    "type": "green",
    "cost": 4,
    "tags": [
      "item",
      "bond"
    ],
    "immediateEffect": {
      "sanityGain": 8,
      "bondGain": 10,
      "resourcesGain": {
        "stamina": 1
      }
    }
  },
  {
    "id": "C120",
    "code": "C120",
    "name": "夜骑山林",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "借着惯性，自行车飞一般钻入月亮河公园山腰那片黑黢黢的山林，数秒之后，柏油路的另一端现出了三人的身影。",
    "type": "green",
    "cost": 6,
    "tags": [
      "freedom",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C121",
    "code": "C121",
    "name": "烫金信纸",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "单小伊伸手递过来的是一张烫金信纸，她背身挂在栏杆上，仰面鼻尖正对天空，轻盈的身姿弯成一道柔韧的弧线，我接过信扫了一眼。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "charm": 1
      },
      "resourcesGain": {
        "stamina": 1
      }
    }
  },
  {
    "id": "C122",
    "code": "C122",
    "name": "三维战棋",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "雪千秋比赛的项目是一种三维战棋，蓝色的光点和线条在特制桌面上方的空中交织构成棋盘，规则还算好懂，我观察了一会，计算量比想象中大。",
    "type": "green",
    "cost": 10,
    "tags": [
      "psy",
      "scheme"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "resourcesGain": {
        "hazard": 2,
        "stamina": 1
      }
    }
  },
  {
    "id": "C123",
    "code": "C123",
    "name": "脑部胶片",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "百叶窗滤进昏黄的光，CT片挂在灯箱上，泛着冷蓝色。",
    "type": "green",
    "cost": 13,
    "tags": [
      "truth",
      "clue"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "attributes": {
        "perception": 1
      },
      "resourcesGain": {
        "clue": 2
      },
      "sanityGain": 4
    }
  },
  {
    "id": "C124",
    "code": "C124",
    "name": "星空灯",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "躺着的小喵努力抬起腿，脚尖刚好够到墙上的开关，一片黑暗，星星点点的光芒从水晶球的帷幕深处亮起，成了房间里唯一的光源，球壳表面的小小缺口旋转着，在头顶留下星月图案的投影。",
    "type": "blue",
    "cost": 9,
    "tags": [
      "sanity",
      "bond"
    ],
    "immediateEffect": {
      "sanityGain": 6
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "sanityGain": 8,
      "bondGain": 5
    }
  },
  {
    "id": "C125",
    "code": "C125",
    "name": "塔罗牌",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "女巫眯眼歪头一笑：“妹妹，想抽张塔罗牌吗？”",
    "type": "blue",
    "cost": 11,
    "tags": [
      "psy",
      "clue"
    ],
    "immediateEffect": {
      "sanityGain": 5
    },
    "blueAction": {
      "resourcesSpend": {
        "psy": 1
      },
      "lookTopPickOne": 2
    }
  },
  {
    "id": "C126",
    "code": "C126",
    "name": "保温杯",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "然后他拧开保温杯灌了一口，说出了那句精准撩动单小伊心弦的话：“我很好奇。”",
    "type": "blue",
    "cost": 18,
    "tags": [
      "trust",
      "truth"
    ],
    "requirements": {
      "minTruth": 4
    },
    "immediateEffect": {
      "resourcesGain": {
        "clue": 2
      }
    },
    "passive": {
      "tagDiscounts": {
        "sanity": 2
      }
    },
    "vp": {
      "fixed": 2
    }
  },
  {
    "id": "C127",
    "code": "C127",
    "name": "黑雨伞",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "五分钟后，黑色雨伞回到B座配电室附近逗留，并再次进入监控死角，此后再未出现。",
    "type": "red",
    "cost": 10,
    "tags": [
      "scheme",
      "clue",
      "event"
    ],
    "immediateEffect": {
      "advanceChaos": 1,
      "resourcesGain": {
        "clue": 1,
        "stamina": 1
      }
    }
  },
  {
    "id": "C128",
    "code": "C128",
    "name": "防火门",
    "pack": "memory",
    "storyEpisode": "OLD-忘川",
    "chapterIndex": 8,
    "memoryQuote": "不到三十秒后，另一道急促的脚步声自上而下奏响，我推开防火门拐向通往C座的走廊，待两人通过后，从单小伊的手提袋底部掏出手枪，功率10%，白色的射线打爆了身后墙沿的LED长明灯，通道里唯一的绿色光源就此停摆。",
    "type": "red",
    "cost": 16,
    "tags": [
      "place",
      "scheme",
      "event"
    ],
    "requirements": {
      "minAuthority": 2
    },
    "immediateEffect": {
      "lightMapNodes": 1,
      "resourcesGain": {
        "hazard": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C129",
    "code": "C129",
    "name": "防滑垫",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "脚底踩在菱形交错的塑料防滑垫上，印出酥酥麻麻的感觉。",
    "type": "green",
    "cost": 4,
    "tags": [
      "place",
      "sanity"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1
      },
      "sanityGain": 5
    }
  },
  {
    "id": "C130",
    "code": "C130",
    "name": "坐过站",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "她一点儿也不恐惧迷路，沙漠中的迷路代表生命危险，而在瀚海城，她可以肆无忌惮探索足迹的边界，坐到哪里是哪里！",
    "type": "green",
    "cost": 9,
    "tags": [
      "outside",
      "clue"
    ],
    "immediateEffect": {
      "attributes": {
        "perception": 1
      },
      "sanityGain": 3
    }
  },
  {
    "id": "C131",
    "code": "C131",
    "name": "拨弄怀表",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "“拜托小林，不是你调了表，时间就能过得更快的耶！”",
    "type": "green",
    "cost": 8,
    "tags": [
      "psy",
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "compute": 1
      },
      "peekTopBuyCount": 3
    }
  },
  {
    "id": "C132",
    "code": "C132",
    "name": "十指相扣",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "游泳馆高悬的电子时钟跳秒，到15:00，小伊拉起我的手，十指悄悄相扣，往更衣间的方向折返。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "bond"
    ],
    "immediateEffect": {
      "bondGain": 15,
      "attributes": {
        "freedom": 1
      }
    }
  },
  {
    "id": "C133",
    "code": "C133",
    "name": "辉夜文书",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "辉夜做出的每次裁定都对应一串独一无二的哈希值，这段64位十六进制字符串被称为辉夜文书。",
    "type": "green",
    "cost": 14,
    "tags": [
      "truth",
      "outside"
    ],
    "requirements": {
      "minTruth": 4
    },
    "immediateEffect": {
      "advanceAuthority": 1,
      "drawCards": 1,
      "resourcesGain": {
        "clue": 2
      }
    }
  },
  {
    "id": "C134",
    "code": "C134",
    "name": "篝火民谣",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "待到转进绿洲，偷得片刻安宁，深沉中带着热烈的民谣从某处唱响，得到呼应，火堆边的夜，与认识或不认识的人碰头，久而久之，婕娜成了反抗军里著名的“公主殿下”。",
    "type": "blue",
    "cost": 11,
    "tags": [
      "place",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 8
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "resourcesGain": {
        "trust": 1
      },
      "sanityGain": 5
    }
  },
  {
    "id": "C135",
    "code": "C135",
    "name": "划正字",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "她亮出指甲，在我的小臂上划下“正”字的一笔，皮肤表面留下浅淡的白痕，但附有因果力的手笔，想要消散可没有那么容易。",
    "type": "blue",
    "cost": 12,
    "tags": [
      "psy",
      "truth"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "bondGain": 10
    },
    "blueAction": {
      "sanitySpend": 5,
      "addSelfTokens": 1,
      "resourcesGain": {
        "psy": 2
      }
    },
    "hasItemTokens": true,
    "tokenName": "刻痕",
    "vp": {
      "perSelfToken": 2,
      "multiplier": 1,
      "maxTotal": 4
    }
  },
  {
    "id": "C136",
    "code": "C136",
    "name": "推门质问",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "圣心把幸福从我的生活中夺走，由我亲自夺回。",
    "type": "blue",
    "cost": 18,
    "tags": [
      "trust",
      "freedom"
    ],
    "requirements": {
      "minAuthority": 3
    },
    "immediateEffect": {
      "advanceChaos": 1
    },
    "passive": {
      "tagDiscounts": {
        "freedom": 2
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C137",
    "code": "C137",
    "name": "夜空烟花",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "紫红色的天空，霓虹辉映，烟火冲天而起，从一点绽开斑斓的绚丽，紧接着是一朵，又一朵。",
    "type": "red",
    "cost": 6,
    "tags": [
      "outside",
      "bond",
      "event"
    ],
    "immediateEffect": {
      "sanityGain": 10,
      "bondGain": 15,
      "resourcesGain": {
        "opp": 1
      }
    }
  },
  {
    "id": "C138",
    "code": "C138",
    "name": "三米跳台",
    "pack": "memory",
    "storyEpisode": "EX-番外",
    "chapterIndex": 9,
    "memoryQuote": "什么都不管了，踮起足尖，轻身一跃。",
    "type": "red",
    "cost": 16,
    "tags": [
      "sanity",
      "freedom",
      "event"
    ],
    "immediateEffect": {
      "expValue": 1,
      "bondGain": 10,
      "drawCards": 2
    }
  },
  {
    "id": "C139",
    "code": "C139",
    "name": "四枚硬币",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "“一个，两个，三个，四个，只剩下四枚硬币啦。”",
    "type": "green",
    "cost": 4,
    "tags": [
      "item"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 1
      },
      "resourcesGain": {
        "stamina": 2
      }
    }
  },
  {
    "id": "C140",
    "code": "C140",
    "name": "棒棒糖",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "最后，我们一人嘴里含了一根棒棒糖，踏上了前往星落码头的旅途。",
    "type": "green",
    "cost": 6,
    "tags": [
      "bond",
      "item"
    ],
    "requirements": {
      "maxChaos": 5
    },
    "immediateEffect": {
      "sanityGain": 10,
      "bondGain": 10,
      "attributes": {
        "physique": 1
      }
    }
  },
  {
    "id": "C141",
    "code": "C141",
    "name": "售票机",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "她后退一步，我自觉地靠边站了站，然后她一记飞踢赏给了自动售票机。",
    "type": "green",
    "cost": 9,
    "tags": [
      "freedom",
      "outside"
    ],
    "immediateEffect": {
      "attributes": {
        "freedom": 1
      },
      "resourcesGain": {
        "opp": 1,
        "stamina": 1
      }
    }
  },
  {
    "id": "C142",
    "code": "C142",
    "name": "紫药水",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "紫药水涂抹在伤口上的感觉让我宛如一条被腌制的咸鱼，“请不要抖”，护士这么说，但我控制不住，单小伊也疼得花枝乱颤，一时间“哎哟”声此起彼伏。",
    "type": "green",
    "cost": 9,
    "tags": [
      "trust",
      "place"
    ],
    "immediateEffect": {
      "attributes": {
        "physique": 2
      },
      "sanityGain": 6
    }
  },
  {
    "id": "C143",
    "code": "C143",
    "name": "白板推演",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "小伊在白板上写下第三行字，接着画出三个箭头，同时指向一个问号。",
    "type": "green",
    "cost": 14,
    "tags": [
      "psy",
      "truth"
    ],
    "requirements": {
      "minTruth": 3
    },
    "immediateEffect": {
      "attributes": {
        "perception": 1,
        "compute": 1
      },
      "sanityGain": 2
    }
  },
  {
    "id": "C144",
    "code": "C144",
    "name": "全息投影",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "然而她张开双臂原地旋转一圈，便化为点点星尘般的碎屑，融入夜色，无迹可寻。",
    "type": "blue",
    "cost": 10,
    "tags": [
      "psy",
      "truth"
    ],
    "blueAction": {
      "resourcesSpend": {
        "psy": 1
      },
      "resourcesGain": {
        "clue": 1
      },
      "sanityGain": 4
    }
  },
  {
    "id": "C145",
    "code": "C145",
    "name": "折纸船",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "孤儿院这些天的氛围有些不一样，节日的气息洋溢，我们到访的时候，小喵正在一只又一只地折着小小的纸船，门框之类的地方，也挂上了叮铃铃的风铃。",
    "type": "blue",
    "cost": 6,
    "tags": [
      "bond",
      "item"
    ],
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "addSelfTokens": 1,
      "sanityGain": 4
    },
    "hasItemTokens": true,
    "tokenName": "纸船",
    "vp": {
      "perSelfToken": 2,
      "multiplier": 1,
      "maxTotal": 3
    }
  },
  {
    "id": "C146",
    "code": "C146",
    "name": "小诊所",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "这样想着此前和此后的事情，我和小伊依偎在一起，眼皮越来越重，单小喵的腿上已经打上了石膏，白色的绷带上扎出一只小小的蝴蝶结。",
    "type": "blue",
    "cost": 17,
    "tags": [
      "place",
      "sanity"
    ],
    "immediateEffect": {
      "sanityGain": 8,
      "bondGain": 15
    },
    "blueAction": {
      "resourcesSpend": {
        "opp": 1
      },
      "sanityGain": 8,
      "resourcesGain": {
        "stamina": 1
      }
    },
    "vp": {
      "fixed": 1
    }
  },
  {
    "id": "C147",
    "code": "C147",
    "name": "躲进货车",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "然后她钻进了一辆运输啤酒的货车。",
    "type": "red",
    "cost": 11,
    "tags": [
      "scheme",
      "event"
    ],
    "immediateEffect": {
      "advanceChaos": 1,
      "resourcesGain": {
        "hazard": 1,
        "opp": 1
      }
    }
  },
  {
    "id": "C148",
    "code": "C148",
    "name": "接受采访",
    "pack": "memory",
    "storyEpisode": "DRAFT-旧稿",
    "chapterIndex": 10,
    "memoryQuote": "接着她对记者们说：“我接受采访。”",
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
