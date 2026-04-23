class Ngt < Formula
  desc "Neighborhood graph and tree for indexing high-dimensional data"
  homepage "https://github.com/yahoojapan/NGT"
  url "https://github.com/yahoojapan/NGT/archive/refs/tags/v2.7.4.tar.gz"
  sha256 "0faad6f5185e5c66868c8907c4dd91f8776782aa81ba1abaeefe3b0774d6e170"
  license "Apache-2.0"

  livecheck do
    url :stable
    strategy :github_latest
  end

  bottle do
    sha256 cellar: :any,                 arm64_tahoe:   "5b3e365c677182adc23181ac97ddafea6627e66a712f21f2826f54d9c40c969e"
    sha256 cellar: :any,                 arm64_sequoia: "47691f0ed74d1f3a24e3289d53a3445a8c4c4f9ee9d5903c4e188bcb99c892d6"
    sha256 cellar: :any,                 arm64_sonoma:  "7d870c0bdbcc53949dd88cc4b5871f86d245ab13e91ef6afc558612178865722"
    sha256 cellar: :any,                 sonoma:        "acd5dbbbfdca0e85e45cbba25cd5e24aa196c026a184312317772462b48cba66"
    sha256 cellar: :any_skip_relocation, arm64_linux:   "2d004177e9b90d09e2b259f93d1b0227ce877c2ffa1716b30276b018ead7fd18"
    sha256 cellar: :any_skip_relocation, x86_64_linux:  "967aecaea32dd7705d29cb2addff1b7692c5e4151f1a19148335f3037fe77748"
  end

  depends_on "cmake" => :build

  on_macos do
    depends_on "libomp"
  end

  on_linux do
    depends_on "openblas"
  end

  patch :DATA

  def install
    args = %W[
      -DCMAKE_INSTALL_RPATH=#{rpath}
      -DCMAKE_POLICY_VERSION_MINIMUM=3.5
      -DNGT_BFLOAT_DISABLED=ON
      -DNGT_AVX_DISABLED=ON
    ]

    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
    pkgshare.install "data"
  end

  test do
    cp_r (pkgshare/"data"), testpath
    system bin/"ngt", "-d", "128", "-o", "c", "create", "index", "data/sift-dataset-5k.tsv"
  end
end

__END__
diff --git a/lib/NGT/PrimitiveComparatorArm.h b/lib/NGT/PrimitiveComparatorArm.h
index 5239c11a364..dcc42ba5a98 100644
--- a/lib/NGT/PrimitiveComparatorArm.h
+++ b/lib/NGT/PrimitiveComparatorArm.h
@@ -18,6 +18,10 @@
 #pragma once
 
 #include "NGT/defines.h"
+#ifdef NGT_HALF_FLOAT
+#include "NGT/half.hpp"
+typedef half_float::half float16;
+#endif
 #include <arm_neon.h>
 #include <cstddef>
 
@@ -463,7 +467,7 @@ class PrimitiveComparator {
     float sum = vaddvq_f32(sum_vec);
 
     while (a < last) {
-      float diff = static_cast<float>(*a++) - static_cast<float>(*b++);
+      float diff = vcvtah_f32_bf16(*a++) - vcvtah_f32_bf16(*b++);
       sum += diff * diff;
     }
 
diff --git a/lib/NGT/PrimitiveComparatorX86.h b/lib/NGT/PrimitiveComparatorX86.h
index 81387cf60fc..a288f1ce93d 100644
--- a/lib/NGT/PrimitiveComparatorX86.h
+++ b/lib/NGT/PrimitiveComparatorX86.h
@@ -186,7 +186,7 @@ class PrimitiveComparator {
       b += 8;
     }
     __m128 sum128 = _mm_add_ps(_mm256_extractf128_ps(sum256, 0), _mm256_extractf128_ps(sum256, 1));
-#else
+#elif defined(__F16C__)
     __m128 sum128 = _mm_setzero_ps();
     __m128 v;
     while (a < last) {
@@ -201,6 +201,13 @@ class PrimitiveComparator {
       a += 8;
       b += 8;
     }
+#else
+    double scalar_sum = 0.0;
+    while (a < last) {
+      const double d = static_cast<double>(*a++) - static_cast<double>(*b++);
+      scalar_sum += d * d;
+    }
+    __m128 sum128 = _mm_set_ss(static_cast<float>(scalar_sum));
 #endif
     __m128 tmp = _mm_hadd_ps(sum128, _mm_set1_ps(0));
     double s   = _mm_cvtss_f32(_mm_shuffle_ps(tmp, tmp, _MM_SHUFFLE(0, 0, 0, 0))) +
@@ -294,7 +301,7 @@ class PrimitiveComparator {
     }
 
     double s = (double)sum;
-#else
+#elif defined(__SSE4_1__)
     __m128 sum                     = _mm_setzero_ps();
     const unsigned char *last      = a + size;
     const unsigned char *lastgroup = last - 7;
@@ -316,6 +323,13 @@ class PrimitiveComparator {
       int d = (int)*a++ - (int)*b++;
       s += d * d;
     }
+#else
+    const unsigned char *last = a + size;
+    double s                  = 0.0;
+    while (a < last) {
+      int d = (int)*a++ - (int)*b++;
+      s += d * d;
+    }
 #endif
     return sqrt(s);
   }
@@ -585,6 +599,7 @@ class PrimitiveComparator {
   inline static double compareL1(const bfloat16 *a, const bfloat16 *b, size_t size) { abort(); }
 #endif
   inline static double compareL1(const unsigned char *a, const unsigned char *b, size_t size) {
+#if defined(__SSE4_1__)
     __m128 sum                     = _mm_setzero_ps();
     const unsigned char *last      = a + size;
     const unsigned char *lastgroup = last - 7;
@@ -607,6 +622,9 @@ class PrimitiveComparator {
       s += d;
     }
     return s;
+#else
+    return compareL1<unsigned char, int>(a, b, size);
+#endif
   }
   inline static double compareL1(const int8_t *a, const int8_t *b, size_t size) {
     return compareL1<int8_t, int>(a, b, size);
@@ -814,7 +832,7 @@ class PrimitiveComparator {
       b += 8;
     }
     __m128 sum128 = _mm_add_ps(_mm256_extractf128_ps(sum256, 0), _mm256_extractf128_ps(sum256, 1));
-#else
+#elif defined(__F16C__)
     __m128 sum128 = _mm_setzero_ps();
     while (a < last) {
       __m128i va = _mm_load_si128(reinterpret_cast<const __m128i *>(a));
@@ -826,6 +844,12 @@ class PrimitiveComparator {
       a += 8;
       b += 8;
     }
+#else
+    double scalar_sum = 0.0;
+    while (a < last) {
+      scalar_sum += static_cast<double>(*a++) * static_cast<double>(*b++);
+    }
+    __m128 sum128 = _mm_set_ss(static_cast<float>(scalar_sum));
 #endif
     __attribute__((aligned(32))) float f[4];
     _mm_store_ps(f, sum128);
@@ -847,7 +871,15 @@ class PrimitiveComparator {
     return sum;
   }
   inline static double compareDotProduct(const int8_t *a, const int8_t *b, size_t size) {
+#if !defined(__SSE4_1__) && !defined(NGT_AVX2) && !defined(NGT_AVX512)
+    double sum = 0.0;
+    for (size_t loc = 0; loc < size; loc++) {
+      sum += static_cast<double>(a[loc]) * static_cast<double>(b[loc]);
+    }
+    return sum;
+#else
     const auto *last = a + size;
+    __m128i sum128   = _mm_setzero_si128();
 #if defined(NGT_AVX512) || defined(NGT_AVX2)
 #if defined(NGT_AVX512)
     __m512i sum512 = _mm512_setzero_si512();
@@ -886,7 +918,7 @@ class PrimitiveComparator {
         b += 32;
       }
     }
-    __m128i sum128 = _mm_add_epi32(_mm256_extracti128_si256(sum256, 0), _mm256_extracti128_si256(sum256, 1));
+    sum128 = _mm_add_epi32(_mm256_extracti128_si256(sum256, 0), _mm256_extracti128_si256(sum256, 1));
 #endif
     {
       const auto *lastgroup = last - 15;
@@ -906,6 +938,7 @@ class PrimitiveComparator {
     __m128i tmp = _mm_hadd_epi32(sum128, _mm_set1_epi32(0));
     double sum  = _mm_extract_epi32(tmp, 0) + _mm_extract_epi32(tmp, 1);
     return sum;
+#endif
   }
   inline static double compareDotProduct(const int8_t *a, const uint8_t *b, size_t size) {
 #if defined(__AVX512VNNI__)
@@ -1096,7 +1129,7 @@ class PrimitiveComparator {
     __m128 am128 = _mm_add_ps(_mm256_extractf128_ps(normA, 0), _mm256_extractf128_ps(normA, 1));
     __m128 bm128 = _mm_add_ps(_mm256_extractf128_ps(normB, 0), _mm256_extractf128_ps(normB, 1));
     __m128 s128  = _mm_add_ps(_mm256_extractf128_ps(sum, 0), _mm256_extractf128_ps(sum, 1));
-#else
+#elif defined(__F16C__)
     __m128 am128 = _mm_setzero_ps();
     __m128 bm128 = _mm_setzero_ps();
     __m128 s128  = _mm_setzero_ps();
@@ -1120,6 +1153,20 @@ class PrimitiveComparator {
       b += 8;
     }
 
+#else
+    double normA = 0.0;
+    double normB = 0.0;
+    double sum   = 0.0;
+    while (a < last) {
+      const double av = static_cast<double>(*a++);
+      const double bv = static_cast<double>(*b++);
+      normA += av * av;
+      normB += bv * bv;
+      sum += av * bv;
+    }
+    __m128 am128 = _mm_set_ss(static_cast<float>(normA));
+    __m128 bm128 = _mm_set_ss(static_cast<float>(normB));
+    __m128 s128  = _mm_set_ss(static_cast<float>(sum));
 #endif
 
     __attribute__((aligned(32))) float f[4];
