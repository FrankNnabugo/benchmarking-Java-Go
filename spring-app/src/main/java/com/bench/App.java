package com.bench;

import java.util.List;
import java.util.Map;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@SpringBootApplication
@RestController
public class App {

    public record EchoRequest(String name, List<Double> values) {}
    public record EchoResponse(String name, int count, double sum, double average) {}

    public static void main(String[] args) {
        SpringApplication.run(App.class, args);
    }

    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "ok");
    }

    @PostMapping("/echo")
    public EchoResponse echo(@RequestBody EchoRequest req) {
        List<Double> values = req.values() == null ? List.of() : req.values();
        double sum = 0;
        for (double v : values) sum += v;
        double avg = values.isEmpty() ? 0 : sum / values.size();
        String name = req.name() == null ? "" : req.name().toUpperCase();
        return new EchoResponse(name, values.size(), sum, avg);
    }
}
