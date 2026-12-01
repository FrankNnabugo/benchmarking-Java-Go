package main

import (
	"net/http"
	"strings"

	"github.com/gin-gonic/gin"
)

type EchoRequest struct {
	Name   string    `json:"name"`
	Values []float64 `json:"values"`
}

type EchoResponse struct {
	Name    string  `json:"name"`
	Count   int     `json:"count"`
	Sum     float64 `json:"sum"`
	Average float64 `json:"average"`
}

func main() {
	gin.SetMode(gin.ReleaseMode)
	r := gin.New()

	r.GET("/health", func(c *gin.Context) {
		c.JSON(http.StatusOK, gin.H{"status": "ok"})
	})

	r.POST("/echo", func(c *gin.Context) {
		var req EchoRequest
		if err := c.ShouldBindJSON(&req); err != nil {
			c.JSON(http.StatusBadRequest, gin.H{"error": "invalid json"})
			return
		}
		sum := 0.0
		for _, v := range req.Values {
			sum += v
		}
		avg := 0.0
		if len(req.Values) > 0 {
			avg = sum / float64(len(req.Values))
		}
		c.JSON(http.StatusOK, EchoResponse{
			Name:    strings.ToUpper(req.Name),
			Count:   len(req.Values),
			Sum:     sum,
			Average: avg,
		})
	})

	r.Run(":8080")
}
