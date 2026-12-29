---
slug: springfox-swagger-notes
title: "Springfox swagger 学习笔记"
summary: "Swagger 是一套API接口的开源规范。使用 Swagger 后端程序员可以很方便的自动生成前后端接口。而无需再每次更新接口时，去改变文…"
date: 2021-08-14
tags: [Spring, Swagger]
dir: backend
---
#### 概述

Swagger 是一套API接口的开源规范。使用 Swagger 后端程序员可以很方便的自动生成前后端接口。而无需再每次更新接口时，去改变文档。而 Springfox 就是对 Swagger 的一层封装，让我们可以再 Spring 环境下使用 Swagger 规范。

#### 开始

maven依赖

```
<!-- springfox 3.0.0 不再需要添加两个依赖性 -->
<dependency>
 <groupId>io.springfox</groupId>
 <artifactId>springfox-boot-starter</artifactId>
 <version>3.0.0</version>
</dependency>
```

再 Spring 启动类或配置类上添加注解 @EnabelOpenApi ，并添加配置类

```
@Configuration
public class SwaggerConfig {
 @Bean
 public Docket createRestApi() {
 return new Docket(DocumentationType.OAS_30) // v2 不同
                .select()
                .apis(RequestHandlerSelectors.basePackage("com.example.swaggerv3.controller")) // 设置扫描路径
                .build();
    }
}
```

接口文档地址: [http://localhost:8080/swagger-ui/](http://localhost:8080/swagger-ui/)

#### 注解
