//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//
import Foundation

/// The words set on the synthetic pages: written for them, so no book is copied. Plain
/// prose of the kind books are made of, with the things readers trip on: numbers,
/// quotes, dashes, a name or two, punctuation of each language.
enum SyntheticText {
    static func passage(_ language: SyntheticPage.Language, _ index: Int) -> String {
        let passages: [String] = switch language {
        case .english: english
        case .simplifiedChinese: chinese
        case .japanese: japanese
        }
        return passages[index % passages.count]
    }

    static func runningHead(_ language: SyntheticPage.Language) -> String {
        switch language {
        case .english: "THE HABIT OF KEEPING THINGS"
        case .simplifiedChinese: "留存的习惯 · 第三章"
        case .japanese: "取っておく習慣　第三章"
        }
    }

    static func footnotes(_ language: SyntheticPage.Language) -> String {
        switch language {
        case .english:
            "1. The survey asked 412 readers how often they returned to a saved page; most said \"rarely\" or \"never.\"\n2. See the second chapter for the difference between a reminder and a reason."
        case .simplifiedChinese:
            "① 这项调查询问了四百一十二位读者，多久会回头看一次保存过的网页。\n② 关于提醒与理由的区别，见第二章。"
        case .japanese:
            "1　この調査では、四百十二人の読者に保存したページをどのくらい見返すかを尋ねた。\n2　通知と理由の違いについては第二章を参照。"
        }
    }

    static let english = [
        """
        Most of what we save, we never see again. A link sent to ourselves at midnight, a photo of a page taken on a train, a recipe kept "for the weekend": each felt important at the moment it was saved, and each was forgotten by the following Tuesday. The problem is not that we save too much. It is that we save without saying why.

        A note that reads "look at this later" tells our future self almost nothing. Later when? Look for what? Compare it with "check whether this lamp fits the shelf by the window before Friday," and the difference is plain. The second note carries its own reason, its own deadline and its own test of whether it still matters.

        In 1987, a librarian in Leeds kept a card for every book she lent to a friend, and on each card she wrote one line: what she hoped the friend would find in it. Twenty years later, she said, the cards were worth more to her than the books. They recorded not what she owned but what she had meant.

        There is a lesson there for anyone who keeps things. The object is rarely the point; the intention is. Write down the intention, and the object becomes easy to find, easy to judge and, quite often, easy to let go.
        """,
        """
        On the morning of 14 March, the river rose by nearly two metres in six hours. The old bridge, built in 1902 and repaired twice since, held; the new footpath beside it did not. By noon the council had closed the road, and by evening the town's one bakery was handing out bread to anyone who asked, free of charge.

        Afterwards, people remembered small things. A boy who carried his grandmother's sewing machine up three flights of stairs. A shop that put a kettle and forty cups on the pavement. A sign, written in marker on the back of a menu, that read simply: "Dry socks inside — take what you need."

        The water went down within a week, but the town kept talking about those days for years. When a local historian later collected their stories, she noticed that almost nobody mentioned the damage. They spoke instead about who had helped, and how quickly, and what it had felt like to be asked for nothing in return.

        It is tempting to think of a flood as an event that happens to a place. The stories suggest otherwise: it is something a place does, together, and remembers in its own words.
        """,
    ]

    static let chinese = [
        """
        我们保存下来的东西，大多数再也没有被打开过。深夜发给自己的链接，在地铁上拍下的一页书，说好“周末再做”的菜谱，在保存的那一刻都显得很重要，可到了下个星期二，几乎都被忘记了。问题并不在于我们保存得太多，而在于我们保存的时候，没有说明为什么。

        一条写着“以后再看”的备注，几乎没有告诉未来的自己任何事情。以后是什么时候？看什么？如果换成“周五之前确认这盏台灯能不能放进窗边的书架”，区别就一目了然。后一条备注带着自己的理由、自己的期限，也带着判断它是否仍然重要的标准。

        一九八七年，一位图书管理员为每一本借给朋友的书都留了一张卡片，卡片上只写一句话：她希望朋友能从书里读到什么。二十年后，她说这些卡片比书本身更珍贵，因为它们记下的不是她拥有什么，而是她曾经想要什么。
        """,
        """
        三月十四日清晨，河水在六个小时里上涨了将近两米。那座建于一九零二年、后来修过两次的老桥挺住了，旁边新修的步道却被冲垮了。中午，镇上封闭了道路；到了傍晚，全镇唯一的面包店开始免费给任何来要的人分发面包。

        后来，人们记住的都是一些小事：一个男孩把奶奶的缝纫机扛上了三层楼；一家小店在门口摆出一壶热水和四十个杯子；菜单背面用马克笔写着一块牌子——“里面有干袜子，需要就拿。”

        洪水一个星期就退了，可小镇谈论那几天谈论了很多年。一位地方史学者后来收集大家的讲述时发现，几乎没有人提到损失，大家说的都是谁帮了忙、帮得有多快，以及被帮助却不必回报是什么感觉。
        """,
    ]

    static let japanese = [
        """
        私たちが保存したものの多くは、二度と開かれることがない。夜中に自分宛てに送ったリンク、電車の中で撮った本の一ページ、「週末に作ろう」と取っておいたレシピ。どれも保存した瞬間には大切に思えたのに、次の火曜日にはほとんど忘れられている。問題は保存しすぎることではない。なぜ保存するのかを書かずに保存することだ。

        「あとで見る」とだけ書いたメモは、未来の自分にほとんど何も伝えない。あとでとはいつなのか。何を見るのか。「金曜日までに、このスタンドが窓際の棚に収まるか確かめる」と書けば、違いは明らかだ。後のメモには、理由と期限と、それがまだ大事かどうかを判断する目安が含まれている。

        一九八七年、ある図書館員は友人に貸した本の一冊一冊にカードを残し、そこに一行だけ書いた。その本から友人に何を見つけてほしいか、である。二十年後、彼女はカードのほうが本よりも大切になったと語った。
        """,
        """
        三月十四日の朝、川の水位は六時間で二メートル近く上がった。一九〇二年に架けられ、その後二度修理された古い橋は持ちこたえたが、隣に新しく造られた遊歩道は流された。昼には町が道路を閉鎖し、夕方には町で一軒だけのパン屋が、求める人に無料でパンを配り始めた。

        後になって人々が覚えていたのは、小さなことばかりだった。祖母のミシンを三階まで運び上げた少年。店先にやかんと四十個のカップを並べた店。メニューの裏にマーカーで書かれた貼り紙には、こうあった。「中に乾いた靴下があります。必要なだけどうぞ。」

        水は一週間で引いたが、町の人々はその数日のことを何年も語り続けた。
        """,
    ]
}
