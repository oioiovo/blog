---
slug: spring-boot-autoconfig
title: "Spring boot 自动配置实现原理 (一)"
summary: "在我们使用 Spring Boot 时候，我们可以明显感受到，相比与 Spring ，Spring Boot 不论是在使用 Spring M…"
date: 2022-03-18
tags: [Spring, Java]
dir: backend
---
在我们使用 Spring Bo*o*t 时候，我们可以明显感受到，相比与 Spring ，Spring Boot 不论是在使用 Spring MVC，还是使用 Mybatis，又或者其他三方库(支持自动配置)，都要少许多繁琐的配置信息。

这都要归功与 Spring Boot 其强大的自动配置特性，给我们提供了一种开箱即用的开发环境。

Spring Boot 为什么可以实现自动配置? 首先我们先要清楚 Spring 是如何进行配置的。

在基于注解的 Spring 中。Spring 可以通过 @Configuration 标注的类来将我们所需要的 Bean 对象注入到容器，在这里面，我们可以灵活的创建Bean对象。所以，当我们想使用 Mybatis、Spring MVC 时，我们只需要在 @Configuration 类下创建需要的 Bean 对象，就可以完成相应的配置。

而自动配置，同样的也是运用的 @Configuration 来进行配置。但不同的是，由于Mybatis，Spring MVC 都是以jar包的形式放在类路径下的。那我们在使用 Spring 如何获取其中的自动配置类呢？

关键在于这里：

![image](/blog/images/posts/spring-boot-autoconfig/001-d06cde72.png)![image](/blog/images/posts/spring-boot-autoconfig/002-a207ca37.png)

查找它的定义，我们可以发现这两个注解，@AutoConfigurationPackage，@Import(AutoConfigurationImportSelector.class)

上面那个注解我们可以先不用管，它的作用是将该注解 basePackages 属性的包，放入 AutoConfigurationPackages Bean 里面，这里没有该属性，则默认是当前注解所在的包

另外一个注解才是自动配置的关键。它通过 @Import 注解去导入自动配置类。AutoConfigurationImportSelector 这个选择器，告诉了 Spring 因该怎么去导入。

![image](/blog/images/posts/spring-boot-autoconfig/003-ac87b6ce.png)

查看其代码，我们发现，这个选择器实现了 DeferredImportSelector 接口。这表示，这个选择器所选择的自动配置类将会在用户定义的 Bean 加载完毕后，在加载进Ioc容器。这也是为什么，当我们一旦定义了某个Bean对象后，自动配置里面的Bean就不加载了的原因。因为，在自动配置中，常使用条件加载去加载某个 Bean 对象(ConditionOnMissingXXX这种)

说回正题，我们来看下选择器是如何选择要加载的自动配置类的。

![image](/blog/images/posts/spring-boot-autoconfig/004-8c453ca0.png)

在这里，判断自动加载是否可用，和 spring.boot.enableautoconfiguration 这个配置有关。当自动加载是开启的时候，接下来，就是通过 getCandidateConfigurations 获取候选的自动配置类，在经过过滤等一系列操作后，返回自动配置类的全限定类名，最后通过反射加载这些对象，并放入Ioc容器

![image](/blog/images/posts/spring-boot-autoconfig/005-5cfadd37.png)

![image](/blog/images/posts/spring-boot-autoconfig/006-81f8c8cf.png)

而这就是获取自动配置类的方式。通过 SpringFactoriesLoader 中的静态方法，去加载所有 spring.factores 下 org.springframework.boot.autoconfigure.EnableAutoConfiguration 键对应的自动配置全限定类名清单，到此为止，我们就有了对 Spring Boot 如何去实现自动配置的一个大概了解了，在我之后的学习中，如果还有什么需要补充或修正的地方，我会及时的反映到上面。
