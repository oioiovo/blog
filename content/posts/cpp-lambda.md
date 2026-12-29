---
slug: cpp-lambda
title: "Lambda 表达式"
summary: "Lambda表达式（也称为匿名函数）在C++中是一种轻量级的、内联定义的函数对象。它们可以在创建时捕获外部变量，并且可以作为参数传递给其他函…"
date: 2026-03-16
tags: [C++]
dir: android/framework
---
Lambda表达式（也称为匿名函数）在C++中是一种轻量级的、内联定义的函数对象。它们可以在创建时捕获外部变量，并且可以作为参数传递给其他函数或方法。

## 定义

![image](/blog/images/posts/cpp-lambda/001-2a44e97d.png)

**上图是闭包的主要组成结构：**

1. **捕获列表** `[...]`：用于指定如何从封闭作用域获取变量。
2. **参数列表**`(parameters)`：类似于普通函数的参数列表。
3. **可变规范**`mutable`：如果存在，允许lambda修改其通过值捕获的变量。
4. **异常说明**`throw()`：可选部分，指定lambda抛出的异常类型。
5. **返回类型**`-> returnType`：可选部分，明确指出lambda的返回类型；如果不指定，编译器会自动推断。
6. **函数体** `{...}`：包含要执行的实际代码。

## 捕获组

捕获组是用来获取外部变量，供lambda内部使用。捕获外部变量的方式有两种：值捕获（拷贝外部变量的值）、引用捕获（获取外部变量的引用）

- **空捕获** `[]`：表示不捕获任何外部变量。
- **按值捕获** `[=]`：默认捕获所有局部变量的副本。
- **按引用捕获** `[&]`：默认捕获所有局部变量的引用。
- **混合捕获**：可以结合使用值捕获和引用捕获，例如 `[=, &a]`表示除了显式按引用捕获的`a`之外，其余都是按值捕获。

### 值捕获

当使用值捕获时，被捕获的变量是该变量的一个拷贝。因此，在多线程环境中更安全，因为每个线程都有自己的副本。然而，对于大型对象来说，这可能会导致性能问题。如需修改被捕获的变量，需要将lambda声明为`mutable`。

```cpp
#include <iostream>
using namespace std;

int main() {
    int a = 10;
    // 值捕获 a：lambda 内部有一个独立的 a 副本
    auto func = [a]() { 
        // a = 20; // 编译报错：值捕获的变量默认 const，需加 mutable
        cout << "lambda 内 a = " << a << endl; // 输出 10
    };
    
    a = 20; // 修改外部 a，不影响 lambda 内的副本
    func(); // 输出：lambda 内 a = 10
    return 0;
}
```

```cpp
auto func = [a]() mutable { 
    a = 20; // mutable 允许修改副本
    cout << "lambda 内 a = " << a << endl; // 输出 20
};
func();
cout << "外部 a = " << a << endl; // 输出 10（原变量不变）
```

### 引用捕获

引用捕获使得lambda可以直接访问原始变量，而不是它的副本。这种方式避免了复制带来的开销，但也带来了潜在的风险，比如悬垂引用（当引用的对象生命周期结束而lambda仍然存活时）。此外，在多线程环境中，必须小心处理共享数据的问题。

```cpp
#include <iostream>
using namespace std;

int main() {
    int a = 10;
    // 引用捕获 a：lambda 内的 a 是原变量的别名
    auto func = [&a]() { 
        a = 20; // 可直接修改原变量，无需 mutable
        cout << "lambda 内 a = " << a << endl; // 输出 20
    };
    
    func();
    cout << "外部 a = " << a << endl; // 输出 20（原变量被修改）
    return 0;
}
```

```cpp
#include <iostream>
using namespace std;

int main() {
    int a = 10;
    // 引用捕获 a：lambda 内的 a 是原变量的别名
    auto func = [&a]() { 
        a = 20; // 可直接修改原变量，无需 mutable
        cout << "lambda 内 a = " << a << endl; // 输出 20
    };
    
    func();
    cout << "外部 a = " << a << endl; // 输出 20（原变量被修改）
    return 0;
}
```

### 通用捕获

C++14，运行再捕获组中引入并初始化新的变量。就像下面这样，可以直接创建一个新的名为ptr的变量，并通过右侧的表达式来初始化。

```cpp
pNums = make_unique<vector<int>>(nums);
//...
      auto a = [ptr = move(pNums)]()
        {
           // use ptr
        };
```

## 参数列表

声明lambda函数可以接受的参数列表。在实际调用执行时，需传递这些参数。参数列表是可选的。如果参数类型是泛型，可以使用auto关键词来作为类型说明

```cpp
auto y = [] (auto first, auto second)
{
    return first + second;
};
```

参考：[https://learn.microsoft.com/zh-cn/cpp/cpp/lambda-expressions-in-cpp?view=msvc-170#constexpr-lambda-expressions](https://learn.microsoft.com/zh-cn/cpp/cpp/lambda-expressions-in-cpp?view=msvc-170#constexpr-lambda-expressions)
