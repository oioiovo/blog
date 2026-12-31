---
slug: spring-boot-notes
title: "Spring Boot 学习笔记"
summary: "Spring Boot 是一个可以让你简单快速的搭建Spring项目的框架。"
date: 2021-08-12
tags: [Spring, Java]
dir: backend
---
#### 概述

Spring Boot 是一个可以让你简单快速的搭建Spring项目的框架。

#### 特性

- 创建独立的Spring应用程序
- 直接嵌入Tomcat、Jetty或Undertow (无需部署WAR文件)
- 提供 “starter” 依赖关系，以简化您的构建配置
- 尽可能自动配置Spring和第三方库
- 提供可用于生产的功能，如指标、运行状况检查和外部化配置
- 绝对没有代码生成，也不需要XML配置

#### Spring Boot 学习总结

Spring Boot 应用，有一个入口类和一个配置文件。入口类用 @SpringBootApplication 注释标注，配置文件放在resources目录下，叫做application.properties。配置文件的配置说明可以参考官方文档

[application.properties配置](https://docs.spring.io/spring-boot/docs/current/reference/html/application-properties.html#application-properties)

下面的Maven插件可以直接将项目打包成能直接运行的jar包

```
<plugin>
<groupId>org.springframework.boot</groupId>
 <artifactId>spring-boot-maven-plugin</artifactId>
 <configuration>
 <excludes>
 <exclude>
 <groupId>org.projectlombok</groupId>
 <artifactId>lombok</artifactId>
 </exclude>
 </excludes>
 </configuration>
</plugin>
```

改变静态资源访问路径

```
spring: 
  mvc: 
    static-path-pattern: /**

  #静态资源文件夹
  resources: 
    static-locations: classpath:/static
    #是否开启静态资源访问
    add-mappings: true
    #静态资源在客户端缓存的时间，单位秒
    cache: 
      period: 1000
```

开启矩阵变量的两种方法

#### Spring Boot 配置文件

| **配置参数名** | **描述** |
| --- | --- |
| spring.application.name | 应用名称 |
| server.port | 访问端口号 |
| spring.datasource.driver-class-name | 数据库驱动类全名 |
| spring.datasource.url | 数据库的url |
| spring.datasource.username | 数据库用户名 |
| spring.datasource.password | 数据库用户密码 |
| server.servlet.session.timeout | session超时时间 |
| spring.mvc.static-path-pattern | 静态资源路径模式 |
| spring.mvc.hiddenmethod.filter | 开启restful方法过滤器 |
| spring.resouces.static-locations | 静态资源文件夹 |
| spring.resources.add-mappings | 是否开启静态资源访问 |
| spring.resources.cache.period | 静态资源客户端缓存时间 |
| server.servlet.context-path | 项目上下文路径 |

#### Spring Boot 注解

等同于@Controller + @ResposeBody

标记 Spring Boot 的入口类

标记配置文件，该文件标记的类，也是一个组件，且默认被代理。直接调用该类的@Bean 方法不会得到两个对象

向IoC容器中注册组件

向IoC容器中注册组件，默认组件名为全类名

条件注入，其子类中有各种条件的注入

导入Spring的XML配置文件

导入properties的配置，必须是容器中的组件才可以使用该注解

开启组件的属性配置功能，并将相应的属性放入组件中，之后将组件放入容器。该注解放在config组件中。该注解适合第三方包注入属性

Spring Boot 的配置类

指定扫描组件的包

将该注解下的类所在的包，及其子包注册

导入Spring自己和我们自定义的配置类，Spring Boot 是按需加载相应的配置类，只有在你导入相应的包时，Spring Boot 的条件装配才会加载配置

请求参数​

​路径参数，可用Map放入所有路径参数

Model中的变量

请求头

cookie值

请求体

矩阵参数

请求Attribute参数
