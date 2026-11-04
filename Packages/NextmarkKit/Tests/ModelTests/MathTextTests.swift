//
//  Copyright © 2026 Gaoliang Luo. All rights reserved.
//
//  This software and associated documentation are proprietary
//  and confidential. Unauthorized copying, modification,
//  distribution, or use of this software is strictly prohibited.
//
//  Created by Gaoliang Luo.
//

import Testing
@testable import Model

struct MathTextTests {
    /// arXiv's titles and abstracts keep their math as TeX.
    @Test func mathIsWrittenInSymbols() {
        #expect(MathText.unicode("Attention in $\\mathcal{O}(n^2)$ time") == "Attention in 𝒪(n²) time")
        #expect(MathText.unicode("$\\alpha$-entmax and $\\beta$-VAE") == "α-entmax and β-VAE")
        #expect(MathText.unicode("Embeddings in $\\mathbb{R}^d$") == "Embeddings in ℝᵈ")
        #expect(MathText.unicode("$x_{\\text{max}} \\leq 1$") == "xₘₐₓ ≤ 1")
        #expect(MathText.unicode("A $\\frac{1}{2}$ step") == "A 1/2 step")
        #expect(MathText.unicode("Error $\\sqrt{n}$") == "Error √n")
        #expect(MathText.unicode("Sorting in $O(n \\log n)$") == "Sorting in O(n log n)")
        #expect(MathText.unicode("$k$-means for $O(n)$ points") == "k-means for O(n) points")
        #expect(MathText.unicode("Inline \\(\\epsilon\\) and display $$\\infty$$") == "Inline ϵ and display ∞")
    }

    @Test func pricesAndPlainTextStayAsTheyAre() {
        #expect(MathText.unicode("From $5 to $10") == "From $5 to $10")
        #expect(MathText.unicode("Costs $20, was $25") == "Costs $20, was $25")
        #expect(MathText.unicode("No math here") == "No math here")
        #expect(MathText.unicode("Fish \\& Chips") == "Fish & Chips")
    }

    @Test func whatHasNoSymbolKeepsAMark() {
        #expect(MathText.unicode("$x_q$") == "x_q")
        #expect(MathText.unicode("$W^{\\top}$") == "Wᵀ")
    }
}
