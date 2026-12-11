package com.hisab;

import org.springframework.boot.SpringApplication;

public class TestHisabBackendApplication {

	public static void main(String[] args) {
		SpringApplication.from(HisabBackendApplication::main).with(TestcontainersConfiguration.class).run(args);
	}

}
