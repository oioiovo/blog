---
slug: rust-basics
title: "Rust 基础"
summary: "Rust 是一门编译型语言，不需要GC。通过引入所有权和生命周期来处理资源回收，号称是内存安全的。"
date: 2025-02-21
tags: [Rust]
dir: tools/rust
---
Rust 是一门编译型语言，不需要GC。通过引入所有权和生命周期来处理资源回收，号称是内存安全的。

# 数据

## 常量

在Rust，常量是用const声明的，这与C++类似。Rust中常量可以直接赋值，也可以使用常量表达式。

**有很重要的一点是，Rust中常量在声明时，必须指明起类型。此外，const和static一样是可以存在于全局作用域的**

```rust
const PI: f32 = 3.141592654;
```

## 变量

在Rust中，声明一个变量是这种格式`let name: type`其中type是可选的（如果可以编译器确定），Rust在编译器可以自行推断起类型（这不是动态类型，Rust是静态类型须在编译器确定）。对于不能再编译器确定的变量，必须声明类型信息，否则报错

### 不可变变量（奇怪的东西）

Rust中，所有的变量都是不可变的（immutable），这听起来很奇怪，变量居然不可变？官网认为这会带来更好的安全性（接受它吧）。在下面的代码中，一旦x赋值，后续不可更改，否则编译报错。

```rust
let x = 1;
x = 1; // ERROR
```

### 变量

在Rust中，声明一个变量需要添加`mut`关键词。

```rust
let mut x = 1;
x = 2; // PASS
```

### 变量的隐藏（Shadowing）

对于某个作用域内中声明的变量，可以通过声明一个同名变量，对其进行隐藏，直到同名变量所在的作用域结束。在被隐藏后，后续引用的变量实际上最后声明的同名变量。如下

```rust
fn main() {
    let x = 5;

    let x = x + 1;

    {
        let x = x * 2;
        println!("The value of x in the inner scope is: {x}"); // 输出12
    }

    println!("The value of x is: {x}"); // 输出6
}
```

隐藏和mut的区别：隐藏本质上是声明一个新变量，可以改变类型。而mut不允许修改类型

注意：let声明的变量只允许在局部作用域中存在，不允许在全局作用域中使用

## 基本数据类型

### 整型

整型默认是i32。isize/usize代表依赖架构

| 长度 | 有符号 | 无符号 |
| --- | --- | --- |
| 8-bit | i8 | u8 |
| 16-bit | i16 | u16 |
| 32-bit | i32 | u32 |
| 64-bit | i64 | u64 |
| 128-bit | i128 | u128 |
| arch | isize | usize |

Rust中整型字面量有如下几种写法

| 数字字面值 | 例子 |
| --- | --- |
| Decimal (十进制) | `98_222` |
| Hex (十六进制) | `0xff` |
| Octal (八进制) | `0o77` |
| Binary (二进制) | `0b1111_0000` |
| Byte (单字节字符)(仅限于`u8`) | `b'A'` |

### 浮点型

浮点型只有f32和f64，默认是f64，且浮点型全是有符号数

### 布尔型

bool，使用`true`或`false`赋值

### 字符类型

char，使用单引号赋值，代表一个Unicode标量值，大小为4字节

### 元组

元组类似于数组，用于组合不同的类型。通过下面方式声明，其长度不可变。

```rust
let tup: (i32, f64, u8) = (500, 6.4, 1);
```

可通过解构（destructuring）语法将其拆分为多个变量

```rust
fn main() {
    let tup = (500, 6.4, 1);

    let (x, y, z) = tup;

    println!("The value of y is: {y}");
}
```

元组也可以像数组那样用下标访问，不过元组是通过.加数字这种形式

```rust
fn main() {
    let x: (i32, f64, u8) = (500, 6.4, 1);

    let five_hundred = x.0;

    let six_point_four = x.1;

    let one = x.2;
}
```

对于空元组（也称为单元unit），用()表示

### 数组

数组是一个定长的数据集合，声明方式如下：

```rust
let months = ["January", "February", "March", "April", "May", "June", "July",
              "August", "September", "October", "November", "December"];

let a: [i32; 5] = [1, 2, 3, 4, 5];
```

也可以像下面的代码这样用一个初始值初始化数组

```rust
let a = [3; 5];
let b = [3, 3, 3, 3, 3]; //等价于
```

数组元素通过下标（index）进行访问

```rust
fn main() {
    let a = [1, 2, 3, 4, 5];

    let first = a[0];
    let second = a[1];
}
```

运行期间，数组访问如果下标超过其数组的长度，会出现数组越界错误

# 语法

## 基本控制语法

### if - else

在Rust中，if - else 其实算是表达式，也即 if - else 代码段是可以返回值的，但这里要求if 和 else 表达式返回的类型必须相同，否则会编译错误。此外还有一点与其他大部分语言不同，Rust中 if 的条件必须是bool类型，否则也会编译报错。

```rust
fn main() {
    let condition = true;
    let number = if condition { 5 } else { 6 };

    if number % 4 == 0 {
        println!("number is divisible by 4");
    } else if number % 3 == 0 {
        println!("number is divisible by 3");
    } else if number % 2 == 0 {
        println!("number is divisible by 2");
    } else {
        println!("number is not divisible by 4, 3, or 2");
    }
}
```

### 循环

Rust中有三种循环，分别是loop、while、for。他们都支持continue和break关键字用于控制循环的流程。

值得注意的是：Rust中的break可以像return那样返回值（在循环中），换句话说，Rust中的循环也是表达式，可以通过break返回值。参考下面的例子

#### loop

loop即重复执行，直到break

```rust
fn main() {    
    loop {
        println!("again!");
    }

    let mut counter = 0;
    let result = loop {
        counter += 1;

        if counter == 10 {
            break counter * 2;
        }
    };

    println!("The result is {result}");
}
```

此外，loop还有个循环标签（loop label）的特殊语法，一般来讲break和continue只作用于最内层的循环，但通过携带loop label标签，可以让break/continue作用与标签所在的循环

```rust
fn main() {
    let mut count = 0;
    'counting_up: loop {
        println!("count = {count}");
        let mut remaining = 10;

        loop {
            println!("remaining = {remaining}");
            if remaining == 9 {
                break;
            }
            if count == 2 {
                break 'counting_up;
            }
            remaining -= 1;
        }

        count += 1;
    }
    println!("End count = {count}");
}
```

#### while

while循环相对简单，既条件为true就继续循环，否则循环结束

```rust
fn main() {
    let mut number = 3;

    while number != 0 {
        println!("{number}!");

        number -= 1;
    }

    println!("LIFTOFF!!!");
}
```

#### for

for循环通常用于遍历数组、列表等集合，就像下面这样。在下面的第一个例子中，通过element访问数组a中的每一个元素；在第二个例子中，使用了标准库提供的Range类型，并调用rev()将其翻转，然后访问每一个元素，需注意的是Range是左闭右开的！

```rust
fn main() {
    let a = [10, 20, 30, 40, 50];

    for element in a {
        println!("the value is: {element}");
    }

    // 范围是[1,4)
    for number in (1..4).rev() {
        println!("{number}!");
    }
    println!("LIFTOFF!!!");
}
```

## 函数

Rust中，函数通过`fn`关键词 + 函数名 (<参数名: 类型>) <->  返回类型> { //函数体 } 的方式声明。参考下例

```rust
fn add(a: i32, b: i32) -> i32 {
    return a + b; // 也可以用表达式写法（不要带分号） a + b
}
```

Rust中的函数，由若干语句和一个可选的表达式构成。其中函数如果由返回值，则可以通过return语句，或者末尾的表达式来返回相应的值。

Rust中

语句（statements）：执行操作但不返回值的指令（函数定义、赋值语句等）；例如：let x = 5;

表达式（expressions）：计算并产生一个值（函数调用、宏调用，块作用域等），表达式的结尾没有分号，否则就是语句；例如：5 + 6

## 所有权

所有权是Rust中的核心概念，通过所有权机制，Rust可以自动的在合适的时机释放掉资源，避免资源的泄露（有点类似C++的RAII）

### 规则

```plain
Rust 中的每一个值都有一个 所有者（owner）。
值在任一时刻有且只有一个所有者。
当所有者（变量）离开作用域，这个值将被丢弃。
```

在Rust中，在作用域内，如果将一个变量赋值给另一个变量，那么他们将在栈上进行拷贝。且默认情况下，旧的变量将无法再使用，除非其实现了Copy trait。对于这种使上一个变量无效的操作，称为移动（move），而对于实现了Copy trait的类型，这种被称为浅拷贝（shallow copy）。如需实现深拷贝（deep copy），则类型必须实现Clone trait。

Rust 在变量离开作用域时，对于实现了Drop trait类型的变量，如果数据没有被move到另一个变量上，那么将调用drop自动回收掉其资源；

## 注释

Rust官方文档介绍了两种注释，行注释和文档注释

### 行注释

以双斜杠开头，只作用于所在的行

```rust
// This is a comments
```

### 文档注释

用于生成API文档的注释，以///或//!开头。文档注释///中的# Examples 可以用来跑单元测试。//!开头的注释一般用于模块，在API文档中它会显示在文档头。

```rust
//! # My Crate
//!
//! `my_crate` is a collection of utilities to make performing certain
//! calculations more convenient.

/// Adds one to the number given.
// --snip--
```
