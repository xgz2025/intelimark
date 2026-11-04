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
import Testing
@testable import Model

struct PageTextTests {
    /// Amazon's phone pages are titled "Amazon.com" alone: no product's name.
    @Test func aShopsBareNameIsNoProductsName() {
        #expect(PageText.namesOnlyTheShop("Amazon.com"))
        #expect(PageText.namesOnlyTheShop("Amazon.co.uk"))
        #expect(PageText.namesOnlyTheShop("Walmart.com"))
        #expect(!PageText.namesOnlyTheShop("Amazon.com: Apple AirPods Pro 2 Wireless Earbuds"))
        #expect(!PageText.namesOnlyTheShop("Insignia 50-inch TV : Target"))
    }

    @Test func skipLinksAndSignInPromptsAreLeftOut() {
        #expect(PageText.withoutFurniture("skip to main contentskip to footer\nApple MacBook Neo, 256GB") == "Apple MacBook Neo, 256GB")
        #expect(PageText.withoutFurniture("Skip to main content\nHi! Sign in or register\nHydroJug ease2o 32 oz") == "HydroJug ease2o 32 oz")
        #expect(PageText.withoutFurniture("Skip to\nMain content\nInsulated water bottle") == "Insulated water bottle")
        // JD's and Taobao's page headers.
        #expect(PageText.withoutFurniture("京东首页\n网页无障碍\n儿童拼接床可调节加宽床边床") == "儿童拼接床可调节加宽床边床")
        // What the page is about stays as it is.
        #expect(PageText.withoutFurniture("Sign in to see member prices on this coat") == "Sign in to see member prices on this coat")
    }
}

struct GatePageTests {
    @Test func signInAndRobotPagesAreGates() {
        #expect(PageText.isGate(title: "登录"))
        #expect(PageText.isGate(title: "Sign in | Amazon"))
        #expect(PageText.isGate(title: "Robot Check"))
        #expect(PageText.isGate(title: "Just a moment..."))
        #expect(!PageText.isGate(title: "Login Rabbit Plush Toy"))
        #expect(!PageText.isGate(title: "Ease2o (32oz) – Black"))
        #expect(!PageText.isGate(title: nil))
    }

    @Test func signInPagesAreKnownByTheirAddress() {
        #expect(PageText.isSignInPage(URL(string: "https://mobile.yangkeduo.com/login.html?from=goods")))
        #expect(PageText.isSignInPage(URL(string: "https://login.m.taobao.com/login.htm")))
        #expect(PageText.isSignInPage(URL(string: "https://plogin.m.jd.com/login/login")))
        #expect(PageText.isSignInPage(URL(string: "https://www.amazon.com/ap/signin")))
        #expect(!PageText.isSignInPage(URL(string: "https://www.amazon.com/Login-Rabbit-Plush-Toy/dp/B0C1")))
        #expect(!PageText.isSignInPage(URL(string: "https://mobile.yangkeduo.com/goods1.html?ps=yT4c6o0bkG")))
        #expect(!PageText.isSignInPage(nil))
    }

    /// JD's instalment plan, "￥10.80 x 3期", isn't a product's name.
    @Test func aPriceIsNoName() {
        #expect(PageText.isPriceLike("￥10.80 x 3期"))
        #expect(PageText.isPriceLike("¥ 299"))
        #expect(PageText.isPriceLike("12 × 3期"))
        #expect(!PageText.isPriceLike("光明优倍牛奶280ml 3.6g蛋白质 低温鲜奶组合装"))
        #expect(!PageText.isPriceLike("Apple Mac Studio M5 Max 64G 1T"))
        #expect(!PageText.isPriceLike(nil))
        #expect(PageText.isTabLabel("用户评价·600+"))
        #expect(!PageText.isTabLabel("Apple/苹果 Mac mini 台式主机 2024款 M4 芯片"))
    }
}
